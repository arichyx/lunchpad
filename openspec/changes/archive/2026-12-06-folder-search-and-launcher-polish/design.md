## Context

The launcher is one AppKit view tree: `IconGridView` owns the search field, folder title, paged
collection view, page indicator, drag snapshots, and the finger-following `GridSwipePager`.
Catalog refreshes arrive from `ApplicationCatalogSynchronizer` on the main queue through
`AppDelegate` and `LunchpadWindow.update`, which share one entry point with user-initiated layout
edits such as drag commits and folder renames.

## Goals / Non-Goals

**Goals:**

- Folder-scoped search with a persistent search field, without disturbing drag-to-remove onto the
  folder title or title renaming.
- Keyboard focus that never silently leaves the search field.
- Swipe and page-turn motion that starts without a hitch, stays continuous with the finger at
  release, and looks the same for every page-turn source.
- Background refreshes that never interrupt the user and never block the main thread on icon
  loading.

**Non-Goals:**

- Global search from inside a folder, search ranking, or transliterated (pinyin) matching.
- Animated folder open/close or scale-based presentation animations.

## Decisions

### Folder search reuses the root search field

The search field is never hidden. Entering a folder clears the query, swaps the placeholder for a
folder-scoped one, and activates an alternative constraint set: the folder title sits below the
search field and the grid starts below the title. `LunchpadGridMetrics.fitting` gains a flag that
reserves the title row, so small displays shrink spacing and then items exactly as they already do
for the root layout. The title row splits the search-to-grid gap (20 pt above and 24 pt below at
the standard size, 10 pt and 14 pt when compact) so the title reads as the grid's heading rather
than as part of the search field. `applySearch` filters `currentFolder.apps` when a folder is open; catalog
refreshes reapply the same scoped query.

Escape handling follows one order everywhere: clear a nonempty query, otherwise leave the folder,
otherwise close the launcher. The window's Escape key uses `IconGridView.handleEscape()`; the
focused search field clears its own query and routes the cancel command of an empty query through
the background-click path, which leaves a folder before it closes.

Alternative considered: revealing a search field in place of the title only while typing. Rejected
by the user in favor of an always-visible field.

### Focus is restored explicitly

Hiding a focused text field moves first responder to the window, and unhiding it does not restore
focus (verified with a scratch AppKit program). The field is no longer hidden, and the grid
refocuses it after presentation, after leaving a folder, and when a title rename ends.
`LunchpadWindow.keyDown` additionally forwards printable key events without Command or Control to
the search field's field editor, so text input methods still receive the original event.

### Snapshot labels share the cell's measurement

`GridItemLabel` wraps, truncates the last visible line, honors `metrics.labelLineLimit`, and takes
its height from the same intrinsic measurement as the cell's Auto Layout label, capped by the room
left under the icon. The label's top edge is placed exactly where the cell's is.

### Background refreshes are deferred, then applied

`LunchpadWindow.update` gains an `isBackgroundRefresh` flag that only the synchronizer path sets;
it becomes `IconGridView.updateItems(deferWhileInteracting:)`.
While an icon press or drag, a swipe tracker, or the pager (swipe, settle, or page transition) is
active, the grid keeps only the newest pending refresh, merging icon invalidations. Pointer
release, drag completion, and pager completion schedule a main-queue flush that applies the
pending refresh once nothing is in flight. User-initiated updates are never deferred and absorb a
pending refresh's icon invalidation.

A deferred or immediate background refresh whose presentation signature (identifiers, names,
paths, folder membership, aliases) equals the current one replaces the stored items without a
reload, so paging, the keyboard-active item, and in-flight gestures are untouched; only icons are
refreshed.

### Icons are revalidated, not evicted

The synchronizer keeps the last stable bundle fingerprints and adds the paths whose fingerprints
were added, removed, or changed to the event-derived bundle paths. Only dropped FSEvents history,
or an event without a bundle path before any baseline exists, still refreshes every icon.

The grid no longer evicts icons. `AppIconCache.refresh(urls:completion:)` reloads icons on the
cache's serial load queue, replaces the cached images, and reports the refreshed paths on the main
actor; visible cells and folder previews then repaint those images in place, and prebuilt pager
pages are discarded. Until then, the previous icon stays on screen.

### One pager for every page turn, prebuilt while idle

`GridSwipePager` keeps its clip view installed above the collection view at alpha 0 once built.
Views drawn at alpha 0 inside a visible window are rasterized ahead of time, so revealing them later
costs about 1 ms instead of about 24 ms (measured with a 105-item scratch hierarchy). The built
content is keyed by the pages it holds, a content generation the grid bumps on every data or
metrics change, the hidden dragged item, and the geometry. The grid schedules a prewarm 0.4 s after
each reload or settle while the window is visible and nothing is in flight; a swipe that starts
before then builds synchronously as before.

Programmatic page turns (page dots, discrete wheel, drag-edge dwell) commit the new page
immediately — the collection view reloads behind the standby pager exactly as before, so drop
resolution and clicks resolve against the new page — and the pager animates the snapshot from the
old page to the new one across the full width. Non-adjacent dot jumps place the destination page
next to the current page. During an icon drag, the dragged item is omitted from the snapshots
because the floating snapshot represents it. The CATransition push remains only as a fallback when
the pager cannot be built.

### Velocity-matched settle curve

`GridSwipePolicy.settleAnimation(distance:velocity:pageWidth:)` returns a duration of 0.2 s plus
0.1 s per page width travelled (clamped to 0.18–0.30 s) and a cubic Bézier whose initial slope `s`
equals the release speed toward the target times the duration divided by the distance. The first
control point is `(0.4, 0.4·s)`, or `(1/s, 1)` once `0.4·s` would exceed 1; the second is
`(0.2, 1)`, so every settle ends at rest. Programmatic turns use the same curve with zero velocity.
Release velocity is damped by the rubber-band factor when the pager is displaced toward a missing
page.

### Presentation can interrupt dismissal

`LunchpadWindow.close` captures its presentation generation, and its completion returns early when
a later presentation has begun. `AppDelegate` treats a window that is still animating its close as
hidden: activation presents it again and the hot key toggles toward visible.

## Risks / Trade-offs

- An alpha-0 prebuilt pager stays in the view tree while the launcher is visible. It is
  hit-test transparent, draws nothing visible, and costs a few hundred small layers of memory.
- Deferring a refresh means a just-installed application appears only after the user releases the
  pointer or the page settles, typically well under a second.
- Folder pages on small displays may use a slightly smaller item scale than the root page because
  the title row needs space.
