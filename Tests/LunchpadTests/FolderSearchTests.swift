import AppKit
import XCTest
@testable import Lunchpad

/// Search inside open folders, Escape order, and keeping keyboard focus on the search field.
@MainActor
final class FolderSearchTests: XCTestCase {
    private var window: NSWindow!
    private var grid: IconGridView!
    private var collectionView: LunchpadCollectionView!
    private var searchField: LunchpadSearchField!
    private var folderTitle: FolderTitleField!
    private var backgroundClicks = 0

    override func setUp() async throws {
        try await super.setUp()
        let items: [LunchpadItem] = [
            .app(app("Alpha")),
            .folder(AppFolder(
                identifier: "folder.tools",
                name: "Tools",
                apps: [app("Hammer"), app("Wrench"), app("Alpine")],
                isSystem: false
            )),
            .app(app("Bravo")),
        ]
        grid = IconGridView(items: items, localizer: AppLocalizer(language: .english))
        window = NSWindow(
            contentRect: NSRect(x: 0, y: -5000, width: 1600, height: 1000),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.contentView = grid
        grid.updateScreenInsets(
            NSEdgeInsets(top: 40, left: 0, bottom: 40, right: 0),
            availableHeight: 1000
        )
        grid.prepareForPresentation(restoredRootPage: 0)
        grid.layoutSubtreeIfNeeded()
        collectionView = grid.subviews.compactMap { $0 as? LunchpadCollectionView }.first
        searchField = grid.subviews.compactMap { $0 as? LunchpadSearchField }.first
        folderTitle = grid.subviews.compactMap { $0 as? FolderTitleField }.first
        backgroundClicks = 0
        grid.onBackgroundClick = { [weak self] in
            self?.backgroundClicks += 1
        }
    }

    override func tearDown() async throws {
        grid = nil
        window = nil
        collectionView = nil
        searchField = nil
        folderTitle = nil
        try await super.tearDown()
    }

    private func app(_ name: String) -> AppItem {
        AppItem(
            identifier: "app.\(name.lowercased())",
            bundleIdentifier: "app.\(name.lowercased())",
            name: name,
            url: URL(fileURLWithPath: "/System/Applications/Calculator.app"),
            creationDate: nil,
            modificationDate: nil
        )
    }

    private var visibleNames: [String] {
        (0..<collectionView.numberOfItems(inSection: 0)).compactMap { index in
            collectionView.item(at: IndexPath(item: index, section: 0))?.view.subviews
                .compactMap { $0 as? NSTextField }.first?.stringValue
        }
    }

    private func mouseEvent(_ type: NSEvent.EventType, at point: NSPoint) -> NSEvent? {
        NSEvent.mouseEvent(
            with: type,
            location: collectionView.convert(point, to: nil),
            modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            eventNumber: 0,
            clickCount: 1,
            pressure: 1
        )
    }

    private func keyEvent(_ characters: String, keyCode: UInt16, flags: NSEvent.ModifierFlags = []) -> NSEvent? {
        NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: flags,
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            characters: characters,
            charactersIgnoringModifiers: characters,
            isARepeat: false,
            keyCode: keyCode
        )
    }

    private func openToolsFolder() throws {
        let frame = try XCTUnwrap(collectionView.item(at: IndexPath(item: 1, section: 0))?.view.frame)
        let center = NSPoint(x: frame.midX, y: frame.midY)
        collectionView.mouseDown(with: try XCTUnwrap(mouseEvent(.leftMouseDown, at: center)))
        collectionView.mouseUp(with: try XCTUnwrap(mouseEvent(.leftMouseUp, at: center)))
        XCTAssertEqual(grid.openFolderIdentifier, "folder.tools")
        grid.layoutSubtreeIfNeeded()
    }

    private func type(_ query: String) {
        searchField.stringValue = query
        searchField.onTextChange?(query)
    }

    func testOpenFolderKeepsSearchVisibleWithTheTitleBelowIt() throws {
        let rootGridTop = collectionView.frame.maxY
        XCTAssertTrue(folderTitle.isHidden)
        XCTAssertEqual(searchField.placeholder, "Search")

        try openToolsFolder()

        XCTAssertFalse(searchField.isHidden, "The search field stays where it is at the root level")
        XCTAssertFalse(folderTitle.isHidden)
        XCTAssertLessThanOrEqual(folderTitle.frame.maxY, searchField.frame.minY)
        XCTAssertLessThanOrEqual(collectionView.frame.maxY, folderTitle.frame.minY)
        XCTAssertLessThan(collectionView.frame.maxY, rootGridTop, "The grid starts below the title")
        XCTAssertEqual(searchField.frame.minY - folderTitle.frame.maxY, 20, accuracy: 0.5)
        XCTAssertEqual(folderTitle.frame.minY - collectionView.frame.maxY, 24, accuracy: 0.5)
        XCTAssertEqual(searchField.placeholder, "Search in “Tools”")

        XCTAssertTrue(grid.dismissOpenFolder())
        grid.layoutSubtreeIfNeeded()
        XCTAssertTrue(folderTitle.isHidden)
        XCTAssertEqual(collectionView.frame.maxY, rootGridTop, accuracy: 0.5)
        XCTAssertEqual(searchField.placeholder, "Search")
    }

    func testFolderSearchMatchesOnlyThatFoldersApplications() throws {
        try openToolsFolder()
        XCTAssertEqual(visibleNames, ["Hammer", "Wrench", "Alpine"])

        type("Al")
        XCTAssertEqual(visibleNames, ["Alpine"], "Alpha at the root level must not match")
        XCTAssertEqual(grid.openFolderIdentifier, "folder.tools")

        type("")
        XCTAssertEqual(visibleNames, ["Hammer", "Wrench", "Alpine"])
    }

    func testEnteringAndLeavingAFolderClearsTheQuery() throws {
        try openToolsFolder()
        type("Ham")
        XCTAssertTrue(grid.dismissOpenFolder())

        XCTAssertEqual(searchField.stringValue, "")
        XCTAssertEqual(visibleNames, ["Alpha", "Tools", "Bravo"])
    }

    func testEscapeClearsTheQueryThenLeavesTheFolderThenCloses() throws {
        try openToolsFolder()
        type("Ham")

        XCTAssertTrue(grid.handleEscape())
        XCTAssertEqual(searchField.stringValue, "")
        XCTAssertEqual(grid.openFolderIdentifier, "folder.tools", "The first Escape only clears")
        XCTAssertEqual(visibleNames, ["Hammer", "Wrench", "Alpine"])

        XCTAssertTrue(grid.handleEscape())
        XCTAssertNil(grid.openFolderIdentifier)

        XCTAssertFalse(grid.handleEscape(), "An empty query at the root level closes Lunchpad")
    }

    func testSearchFieldCancelLeavesAFolderBeforeClosing() throws {
        try openToolsFolder()

        searchField.onCancel?()
        XCTAssertNil(grid.openFolderIdentifier)
        XCTAssertEqual(backgroundClicks, 0)

        searchField.onCancel?()
        XCTAssertEqual(backgroundClicks, 1)
    }

    func testSearchFieldRegainsFocusAfterLeavingAFolder() throws {
        try openToolsFolder()
        window.makeFirstResponder(nil)
        XCTAssertFalse(searchField.hasKeyboardFocus)

        XCTAssertTrue(grid.dismissOpenFolder())

        XCTAssertTrue(searchField.hasKeyboardFocus)
    }

    func testSearchFieldRegainsFocusWhenARenameEnds() throws {
        let menu = try XCTUnwrap(grid.folderContextMenu(forItemAt: IndexPath(item: 1, section: 0)))
        menu.performActionForItem(at: 0)
        XCTAssertTrue(grid.isEditingFolderTitle)
        XCTAssertFalse(searchField.hasKeyboardFocus)

        grid.commitFolderTitleEdit()

        XCTAssertTrue(searchField.hasKeyboardFocus)
    }

    func testTypingWithoutFocusSearches() throws {
        window.makeFirstResponder(nil)
        XCTAssertFalse(searchField.hasKeyboardFocus)

        XCTAssertTrue(grid.routeTypingToSearch(try XCTUnwrap(keyEvent("b", keyCode: 11))))

        XCTAssertTrue(searchField.hasKeyboardFocus)
        XCTAssertEqual(searchField.stringValue, "b")
        XCTAssertEqual(visibleNames, ["Bravo"])
    }

    func testOnlyPlainPrintableKeysCountAsSearchTyping() throws {
        XCTAssertTrue(IconGridView.isSearchTyping(try XCTUnwrap(keyEvent("a", keyCode: 0))))
        XCTAssertTrue(IconGridView.isSearchTyping(try XCTUnwrap(keyEvent("A", keyCode: 0, flags: .shift))))
        XCTAssertFalse(IconGridView.isSearchTyping(try XCTUnwrap(keyEvent("a", keyCode: 0, flags: .command))))
        XCTAssertFalse(IconGridView.isSearchTyping(try XCTUnwrap(keyEvent("a", keyCode: 0, flags: .control))))
        XCTAssertFalse(IconGridView.isSearchTyping(try XCTUnwrap(keyEvent("\r", keyCode: 36))))
        XCTAssertFalse(IconGridView.isSearchTyping(try XCTUnwrap(keyEvent("\u{7f}", keyCode: 51))))
        let leftArrow = String(UnicodeScalar(UInt32(NSLeftArrowFunctionKey))!)
        XCTAssertFalse(IconGridView.isSearchTyping(try XCTUnwrap(keyEvent(leftArrow, keyCode: 123))))
    }

    func testSearchCrossfadesOnlyWhenSearchStartsOrEnds() {
        type("A")
        XCTAssertEqual(grid.lastPageTransition?.type, .fade, "Starting a search crossfades")

        type("Al")
        XCTAssertNil(grid.lastPageTransition, "Refining a query updates without another fade")

        type("")
        XCTAssertEqual(grid.lastPageTransition?.type, .fade, "Ending a search crossfades")
    }
}
