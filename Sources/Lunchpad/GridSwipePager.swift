import AppKit
import QuartzCore

/// What the swipe pager needs from the grid that hosts it.
@MainActor
protocol GridSwipePagerHost: AnyObject {
    /// The view the pager covers; pages travel its full width.
    var swipeHostView: NSView { get }
    /// The real grid, which the pager stands in for while it is on screen.
    var swipeCollectionView: LunchpadCollectionView { get }
    /// Whether the current content has more than one page.
    var isSwipePagingAllowed: Bool { get }
    var swipeMetrics: LunchpadGridMetrics { get }
    /// The page the collection view currently presents.
    var swipeCurrentPage: Int { get }
    /// Changes whenever page contents, the hidden item, or metrics change, so prebuilt snapshots
    /// can tell they are stale.
    var swipeContentGeneration: Int { get }
    /// Items of an absolute page, empty when that page does not exist. A `nil` entry keeps its
    /// slot empty in the snapshot, such as the icon an arrangement drag is carrying.
    func swipeItems(onPage page: Int) -> [LunchpadItem?]
    /// A grid slot's frame in collection-view coordinates.
    func swipeSlotFrame(at slot: Int) -> NSRect
    /// A swipe settled on a neighbor page; the host commits that page without another
    /// transition, because the pager already moved it into place.
    func swipePagerDidSettle(onPageOffset offset: Int)
    /// The pager finished a settle or page transition and no longer covers the grid.
    func swipePagerDidFinish()
}

/// The full-width pager that stands in for the collection view while pages move: finger and
/// trackpad swipes, and programmatic page turns (page dots, notched wheels, drag-edge dwell).
///
/// A fixed clip view spanning the host holds a translating content view with static snapshots of
/// pages. Pages travel the whole screen width like the real Launchpad: each page snapshot keeps its
/// own grid inset, so icons slide across the outer margins instead of being cut at them. Moving the
/// frame (not a layer transform) keeps AppKit's managed layer geometry out of the way.
///
/// Building a page set costs tens of milliseconds, mostly text rendering. The built snapshots stay
/// installed at alpha 0 between uses, so the host can prebuild them while idle (`prewarm()`): views
/// in a visible window are drawn even when transparent, and revealing them later costs about a
/// millisecond. They are reused for as long as their pages, the host's content generation, and the
/// geometry still match.
@MainActor
final class GridSwipePager {
    /// A plain container in the collection view's flipped coordinate space, so grid slot frames
    /// can be reused unchanged for the snapshot pages. It is transparent to hit testing: it is pure
    /// presentation, and letting it swallow events would wedge the launcher once a swipe hides the
    /// tracked collection view.
    final class PagerView: NSView {
        override var isFlipped: Bool { true }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }

    /// A page snapshot and its horizontal position, in page units, relative to the content origin.
    private struct Placement: Equatable {
        let page: Int
        let offset: Int
    }

    private struct BuildKey: Equatable {
        let placements: [Placement]
        let contentGeneration: Int
        let hostSize: CGSize
        let pageFrame: CGRect
        let metrics: LunchpadGridMetrics
    }

    private enum Settle {
        /// A released swipe; a nonzero offset is committed by the host after the animation.
        case swipe(offset: Int)
        /// A programmatic page turn the host already committed before the animation started.
        case transition
    }

    private weak var host: GridSwipePagerHost?
    private var clipView: PagerView?
    private var contentView: PagerView?
    private var builtKey: BuildKey?
    /// Snapshot image views whose icons were uncached at build time, paired with their URLs so
    /// later movement events can repaint them as the background prewarm fills the cache.
    private var pendingIcons: [(imageView: NSImageView, url: URL)] = []
    /// The animation in progress, or nil while the fingers are down and while nothing is on
    /// screen. The host commits it before a new input begins so every gesture resolves against
    /// what the user can actually see.
    private var settle: Settle?
    /// The current horizontal translation in points; 0 while no swipe is active.
    private(set) var translation: CGFloat = 0
    /// Invalidates a pending settle when the pager is rebuilt or torn down first.
    private var generation = 0

    init(host: GridSwipePagerHost) {
        self.host = host
    }

    /// Whether the pager is on screen in place of the collection view.
    private(set) var isActive = false

    /// Whether a released swipe or a page transition is still animating to its destination.
    var isSettling: Bool { settle != nil }

    /// Whether snapshots are built and installed, visible or not (diagnostics and tests).
    var hasBuiltPages: Bool { clipView != nil }

    /// The settle curve of the most recent swipe release or page transition (diagnostics and
    /// tests).
    private(set) var lastSettleAnimation: GridSettleAnimation?

    // MARK: Swipes

    /// Follows the fingers. Dragging right (positive) reveals the previous page; dragging left
    /// reveals the next.
    func move(rawTranslation: CGFloat) {
        // A new gesture may arrive before the previous settle timer fires. Commit the page that
        // is already visually winning before interpreting this translation against its neighbors.
        finishSettleImmediately()
        // The host only changes whether paging is allowed alongside a reload, which always tears
        // down an in-flight swipe first, so it cannot go stale in the middle of a gesture.
        guard let host, host.isSwipePagingAllowed else { return }
        // A drag event re-engages the pager: a completion still pending from an earlier release
        // (quick successive swipes reuse the settling pager) must not fire now.
        generation += 1
        if !isActive {
            guard show(placements: swipePlacements(around: host.swipeCurrentPage, host: host)) else {
                return
            }
        }

        let direction = rawTranslation >= 0 ? -1 : 1
        let hasNeighbor = !host.swipeItems(onPage: host.swipeCurrentPage + direction).isEmpty
        var displayed = GridSwipePolicy.displayTranslation(
            raw: rawTranslation,
            hasNeighbor: hasNeighbor
        )
        if hasNeighbor {
            // Both pages are already on screen; never slide past the neighbor's far edge.
            let pageUnit = host.swipeHostView.bounds.width
            displayed = min(max(displayed, -pageUnit), pageUnit)
        }
        translation = displayed
        contentView?.frame.origin.x = displayed
        fillMissingIcons()
    }

    /// Settles on the neighbor the release committed to, or back on the current page, leaving at
    /// the release speed.
    func end(velocity: CGFloat) {
        guard let host, isActive, settle == nil, let contentView else { return }
        let page = host.swipeCurrentPage
        let pageUnit = host.swipeHostView.bounds.width
        var direction = GridSwipePolicy.commitDirection(
            translation: translation,
            velocity: velocity,
            pagerWidth: pageUnit
        )
        if host.swipeItems(onPage: page + direction).isEmpty {
            direction = 0
        }

        let current = contentView.frame.origin.x
        let target: CGFloat = direction == 0 ? 0 : -CGFloat(direction) * pageUnit
        // A pager displaced toward a missing page moves slower than the finger (rubber band).
        let displacedTowardMissingPage = current != 0
            && host.swipeItems(onPage: page + (current > 0 ? -1 : 1)).isEmpty
        let displayVelocity = displacedTowardMissingPage
            ? velocity * GridSwipePolicy.rubberBandDamping
            : velocity
        let travel = target - current
        let speedTowardTarget = travel == 0 ? 0 : (travel > 0 ? displayVelocity : -displayVelocity)

        settle = .swipe(offset: direction)
        translation = 0
        animateContent(
            to: target,
            with: GridSwipePolicy.settleAnimation(
                distance: travel,
                velocity: speedTowardTarget,
                pageWidth: pageUnit
            )
        )
    }

    // MARK: Programmatic page turns

    /// Slides from `fromPage` to `toPage` across the full width. `commit` runs after the snapshot
    /// covers the grid and before the motion starts; the host switches the collection view to the
    /// destination page there, so input during the animation resolves against that page. Returns
    /// false, without calling `commit`, when no snapshot can be shown.
    @discardableResult
    func animateTransition(from fromPage: Int, to toPage: Int, commit: () -> Void) -> Bool {
        finishSettleImmediately()
        guard let host, fromPage != toPage, !isActive else { return false }
        let direction = toPage > fromPage ? 1 : -1
        // An adjacent turn reuses the swipe page set around `fromPage`, which a prewarm may already
        // have built. A jump places the destination directly beside the current page.
        let placements = abs(toPage - fromPage) == 1
            ? swipePlacements(around: fromPage, host: host)
            : [Placement(page: fromPage, offset: 0), Placement(page: toPage, offset: direction)]
        generation += 1
        guard show(placements: placements) else { return false }

        commit()
        // The commit's reload must leave the pager in place; bail out if anything tore it down.
        guard isActive else { return true }
        settle = .transition
        let pageUnit = host.swipeHostView.bounds.width
        animateContent(
            to: -CGFloat(direction) * pageUnit,
            with: GridSwipePolicy.settleAnimation(
                distance: pageUnit,
                velocity: 0,
                pageWidth: pageUnit
            )
        )
        return true
    }

    // MARK: Lifecycle

    /// Completes the visible settle immediately. Invoked before a fresh pointer or wheel gesture
    /// so quick successive swipes advance from the first swipe's destination instead of
    /// invalidating its delayed page commit.
    func finishSettleImmediately() {
        guard settle != nil else { return }
        generation += 1
        contentView?.layer?.removeAllAnimations()
        completeSettle()
    }

    /// Tears down an in-flight swipe instantly and discards its snapshots. Every content reload
    /// calls this, so the pager can never survive into a page or dataset it no longer represents.
    func cancel() {
        generation += 1
        settle = nil
        hide()
        discard()
    }

    /// Builds the swipe page set around the current page while idle, installed at alpha 0, so the
    /// next swipe or adjacent page turn only has to reveal it.
    func prewarm() {
        guard let host, !isActive, settle == nil, host.isSwipePagingAllowed else { return }
        _ = build(placements: swipePlacements(around: host.swipeCurrentPage, host: host))
    }

    /// Forces the next use to rebuild, for example after icons changed. Snapshots on screen stay
    /// until the motion ends.
    func invalidateSnapshots() {
        if isActive {
            builtKey = nil
        } else {
            discard()
        }
    }

    // MARK: Presentation

    private func swipePlacements(around page: Int, host: GridSwipePagerHost) -> [Placement] {
        // Both neighbors are materialized up front: reversing a swipe mid-gesture must not rebuild
        // (and repaint) the pages the fingers are following.
        [Placement(page: page, offset: 0)] + [-1, 1].compactMap { offset in
            host.swipeItems(onPage: page + offset).isEmpty
                ? nil
                : Placement(page: page + offset, offset: offset)
        }
    }

    private func show(placements: [Placement]) -> Bool {
        guard let host, build(placements: placements), let clipView, let contentView else {
            return false
        }
        contentView.frame.origin.x = 0
        clipView.alphaValue = 1
        isActive = true
        // Standby rather than hidden: hidden views stop receiving the drag and mouse-up events
        // AppKit still owes the mouse-down view, which would strand the gesture mid-flight.
        host.swipeCollectionView.isSwipeStandby = true
        fillMissingIcons()
        return true
    }

    private func hide() {
        if let contentView {
            contentView.layer?.removeAllAnimations()
            contentView.frame.origin.x = 0
        }
        clipView?.alphaValue = 0
        translation = 0
        if isActive {
            isActive = false
            host?.swipeCollectionView.isSwipeStandby = false
        }
    }

    private func discard() {
        clipView?.removeFromSuperview()
        clipView = nil
        contentView = nil
        builtKey = nil
        pendingIcons.removeAll()
    }

    private func animateContent(to target: CGFloat, with animation: GridSettleAnimation) {
        guard let clipView, let contentView else { return }
        lastSettleAnimation = animation
        var settleFrame = contentView.frame
        settleFrame.origin.x = target
        NSAnimationContext.runAnimationGroup { context in
            context.duration = animation.duration
            context.timingFunction = animation.timingFunction
            contentView.animator().frame = settleFrame
        }

        // Follow the drag-settle pattern: a delayed main-queue hop instead of a Core Animation
        // completion, which offscreen layers do not deliver reliably. The generation check
        // invalidates the completion when a rebuild or content reload tears the pager down first.
        let settleGeneration = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + animation.duration + 0.05) { [weak self] in
            guard let self, self.generation == settleGeneration else { return }
            // Use the retained clip identity to ensure an unrelated pager was not substituted
            // without also changing the generation.
            guard self.clipView === clipView else { return }
            self.completeSettle()
        }
    }

    private func completeSettle() {
        guard let finished = settle else { return }
        settle = nil
        hide()
        if case .swipe(let offset) = finished, offset != 0 {
            host?.swipePagerDidSettle(onPageOffset: offset)
        }
        host?.swipePagerDidFinish()
    }

    /// Makes `placements` the installed page set, reusing the existing snapshots when they still
    /// match. Returns false when the host has no geometry to build against yet.
    private func build(placements: [Placement]) -> Bool {
        guard let host else { return false }
        let hostView = host.swipeHostView
        let collectionView = host.swipeCollectionView
        let bounds = hostView.bounds
        guard bounds.width > 0, bounds.height > 0 else { return false }

        // Each page snapshot keeps its grid inset inside its own full-width page unit; at rest the
        // current page's icons land exactly where the real collection view draws them. The y must
        // be flipped with the container: the host measures from the bottom, the flipped pager
        // content from the top.
        let pageFrame = CGRect(
            x: collectionView.frame.minX,
            y: bounds.height - collectionView.frame.maxY,
            width: collectionView.frame.width,
            height: collectionView.frame.height
        )
        let key = BuildKey(
            placements: placements,
            contentGeneration: host.swipeContentGeneration,
            hostSize: bounds.size,
            pageFrame: pageFrame,
            metrics: host.swipeMetrics
        )
        if key == builtKey, let clipView, clipView.superview === hostView {
            return true
        }
        discard()

        // The clip spans the whole host: pages travel the full screen width, and their icons pass
        // across the outer margins instead of vanishing at an invisible wall where the grid area
        // ends. Nothing can render past the screen edge.
        let clip = PagerView(frame: bounds)
        clip.wantsLayer = true
        clip.layer?.masksToBounds = true
        clip.alphaValue = 0

        let pageUnit = bounds.width
        let content = PagerView(frame: CGRect(origin: .zero, size: bounds.size))
        for placement in placements {
            content.addSubview(
                makePageSnapshot(
                    items: host.swipeItems(onPage: placement.page),
                    frame: pageFrame.offsetBy(dx: CGFloat(placement.offset) * pageUnit, dy: 0),
                    host: host
                )
            )
        }
        clip.addSubview(content)
        // Above the pages' stand-in view, below the page indicator so the dots stay visible.
        hostView.addSubview(clip, positioned: .above, relativeTo: collectionView)
        clipView = clip
        contentView = content
        builtKey = key
        return true
    }

    /// Repaints snapshot icons whose images were still uncached when the pager was built. The
    /// background prewarm fills the cache on its own cadence; each movement event picks up
    /// whatever has become ready.
    private func fillMissingIcons() {
        guard !pendingIcons.isEmpty else { return }
        pendingIcons.removeAll { imageView, url in
            let image = AppIconCache.shared.cachedIcon(for: url)
            imageView.image = image
            return image != nil
        }
    }

    /// A static copy of one page in flipped grid coordinates: cached icons above their labels,
    /// laid out like an `AppIconCell`.
    private func makePageSnapshot(
        items: [LunchpadItem?],
        frame: NSRect,
        host: GridSwipePagerHost
    ) -> NSView {
        let view = PagerView(frame: frame)
        for (slot, item) in items.enumerated() {
            guard let item else { continue }
            view.addSubview(
                makeItemView(
                    for: item,
                    frame: host.swipeSlotFrame(at: slot),
                    metrics: host.swipeMetrics
                )
            )
        }
        return view
    }

    private func makeItemView(
        for item: LunchpadItem,
        frame: NSRect,
        metrics: LunchpadGridMetrics
    ) -> NSView {
        let container = PagerView(frame: frame)
        let iconSide = metrics.iconSide
        let iconFrame = NSRect(
            x: (frame.width - iconSide) / 2,
            y: 0,
            width: iconSide,
            height: iconSide
        )
        switch item {
        case .app(let app):
            let imageView = NSImageView(frame: iconFrame)
            imageView.imageScaling = .scaleProportionallyUpOrDown
            // Never load synchronously here: a swipe may build over a hundred icons and a cold
            // cache would stall the main thread on Launch Services during the gesture. Misses are
            // queued for the background prewarm and repainted as they arrive.
            imageView.image = AppIconCache.shared.cachedIcon(for: app.url)
            if imageView.image == nil {
                pendingIcons.append((imageView, app.url))
            }
            container.addSubview(imageView)
        case .folder(let folder):
            let folderView = FolderIconView(frame: iconFrame)
            folderView.configureCached(with: Array(folder.apps.prefix(9)))
            container.addSubview(folderView)
        }

        container.addSubview(GridItemLabel.make(
            name: item.name,
            width: frame.width,
            top: iconSide + metrics.labelSpacing,
            containerHeight: frame.height,
            flipped: true,
            metrics: metrics
        ))
        return container
    }
}

/// The name shown under icons in pager and drag snapshots. It reproduces `AppIconCell`'s label —
/// wrapping, line limit, truncation, measured height, and position — so a snapshot never changes
/// how a name reads when it takes over from the real cell.
@MainActor
enum GridItemLabel {
    /// - Parameters:
    ///   - width: The cell width; the label's alignment rect spans it, as in `AppIconCell`.
    ///   - top: Distance from the container's top edge to the label's top edge.
    ///   - containerHeight: The container height, which bounds the label like the cell's bottom
    ///     edge does.
    ///   - flipped: Whether the container's y axis grows downward.
    static func make(
        name: String,
        width: CGFloat,
        top: CGFloat,
        containerHeight: CGFloat,
        flipped: Bool,
        metrics: LunchpadGridMetrics
    ) -> NSTextField {
        let label = NSTextField(labelWithString: name)
        label.font = .systemFont(ofSize: metrics.labelFontSize, weight: .regular)
        label.textColor = .white
        label.alignment = .center
        label.lineBreakMode = .byTruncatingTail
        label.cell?.truncatesLastVisibleLine = true
        label.cell?.wraps = true
        label.maximumNumberOfLines = metrics.labelLineLimit
        // The cell's Auto Layout label takes its intrinsic height for the cell width, compressed to
        // the room left under the icon. Measure the same way.
        label.preferredMaxLayoutWidth = width
        let available = max(0, containerHeight - top)
        let height = min(ceil(label.intrinsicContentSize.height), available)
        // `AppIconCell` pins its label's alignment rect to the cell edges, and a text field's frame
        // extends past its alignment rect on both sides. Place the snapshot the same way so a name
        // that fits in the cell is not truncated while it is shown by a snapshot.
        label.frame = label.frame(forAlignmentRect: NSRect(
            x: 0,
            y: flipped ? top : containerHeight - top - height,
            width: width,
            height: height
        ))
        return label
    }
}
