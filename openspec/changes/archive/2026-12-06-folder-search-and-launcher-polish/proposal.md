# Proposal: Folder search and launcher interaction polish

## Why

A review of the launcher found one missing capability and several interaction defects:

- Search is only available at the root level. Inside an open folder the search field is hidden,
  so a large folder cannot be filtered, and hiding the focused field silently drops keyboard
  focus: after leaving a folder, typing no longer searches until the launcher is reopened.
- Swipe and drag snapshots draw application names on one line while grid cells wrap them onto two,
  so long names visibly change at the start and end of every swipe and when an icon is lifted.
- A background catalog refresh (for example an application updating itself) cancels an in-flight
  icon drag or swipe and clears the keyboard-active item, even when nothing visible changed.
- An activation that arrives during the close fade (pressing the hot key twice quickly, or a pinch
  right after a dismissal) is ignored.
- The swipe pager builds roughly a hundred snapshot views on the first movement of every swipe,
  measured at about 25 ms on Apple Silicon: two to three dropped frames at 120 Hz.
- Removing or atomically replacing an application reports only the parent directory, which clears
  the entire icon cache; visible icons then reload synchronously on the main thread.
- Page dots are rebuilt on every reload and every search keystroke replays a crossfade.
- A released swipe settles with a fixed 0.22 s ease-out regardless of finger speed, so the page
  visibly jumps ahead of a slow release; page-dot, wheel, and drag-edge turns use a different
  grid-width push transition than finger swipes.

## What Changes

- Add folder-scoped search: the search field stays at the top while a folder is open, the folder
  title moves below it, and a query filters only that folder's applications. Escape clears the
  query, then leaves the folder, then closes the launcher.
- Keep keyboard focus in the search field across folder navigation and title renames, and route
  typing into the search field whenever it has lost focus.
- Render snapshot labels with the same line count and position as grid cells.
- Defer background catalog refreshes while a drag, press, swipe, or page transition is in flight,
  and refresh only icons in place when a refresh does not change the presented catalog.
- Let an activation during the close fade present the launcher again.
- Prebuild the swipe pager's pages while idle and reuse them when a swipe starts.
- Derive icon invalidation from bundle fingerprint differences and keep the previous icon on
  screen until its replacement has loaded in the background.
- Reuse page dots; update search results within an active query without a crossfade.
- Match the settle curve to the release velocity, and slide page-dot, wheel, and drag-edge page
  turns across the full width with the same pager used by swipes.

## Impact

- Affected specs: `launcher-interface`, `logical-folders`, `application-catalog`,
  `activation-and-lifecycle`
- Affected code: `IconGridView`, `GridSwipePager`, `GridSwipePolicy`, `LunchpadCollectionView`,
  `LunchpadSearchField`, `FolderTitleField`, `AppIconCell`/`AppIconCache`, `PageIndicatorView`,
  `LunchpadGridMetrics`, `LunchpadWindow`, `AppDelegate`, `ApplicationCatalogSynchronizer`, and
  the localized strings.
- No database migration, new permission, or packaging change.
