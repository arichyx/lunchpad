# Tasks

## 1. Folder search and focus

- [x] 1.1 Keep the search field visible in folders, place the folder title below it, and reserve the
  title row in `LunchpadGridMetrics.fitting`
- [x] 1.2 Scope `applySearch` and catalog refreshes to the open folder; clear the query when
  entering or leaving a folder; add the folder-scoped placeholder in en and zh-Hans
- [x] 1.3 Centralize Escape: clear query, then leave folder, then close
- [x] 1.4 Refocus the search field on presentation, after leaving a folder, and when a rename ends;
  forward printable keystrokes to the search field when it lost focus

## 2. Snapshots and page-turn motion

- [x] 2.1 Give `GridItemLabel` the cell's wrapping, line limit, height, and position
- [x] 2.2 Add `GridSwipePolicy.settleAnimation` and use it for swipe settles
- [x] 2.3 Keep the pager's built pages installed at alpha 0, key them by pages, content generation,
  hidden item, and geometry, and prewarm them while idle
- [x] 2.4 Route page-dot, discrete-wheel, and drag-edge turns through a pager transition, omitting
  the dragged item from snapshots

## 3. Background refresh and icons

- [x] 3.1 Defer background refreshes while an interaction is in flight and flush afterward
- [x] 3.2 Apply a refresh with an unchanged presentation signature without reloading
- [x] 3.3 Add `AppIconCache.refresh(urls:completion:)` and repaint visible cells in place
- [x] 3.4 Derive icon invalidation from stable fingerprint differences in the synchronizer

## 4. Lifecycle and small fixes

- [x] 4.1 Let activation interrupt the close fade and guard the close completion by generation
- [x] 4.2 Reuse page-indicator dots; skip crossfades between nonempty queries

## 5. Validation

- [x] 5.1 Tests: folder search and Escape order, focus restoration, snapshot label parity, settle
  curve, programmatic page transitions, deferred refresh, icon refresh, fingerprint diff, close
  interruption, page indicator reuse
- [x] 5.2 Update existing tests whose expectations changed (hidden search field in folders, push
  transition during drag)
- [x] 5.3 Update README where folder search or page-turn behavior is described
- [x] 5.4 Run the full Swift test suite and `git diff --check`
