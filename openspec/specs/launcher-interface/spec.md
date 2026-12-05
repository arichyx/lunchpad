# Launcher Interface Specification

## Purpose

Define the full-screen Launchpad-style presentation, navigation, search, click semantics, and
screen-edge behavior.
## Requirements
### Requirement: Full-screen presentation

Lunchpad SHALL present a borderless, blurred interface across the active screen while leaving the macOS Dock visible and interactive above its backdrop.

#### Scenario: Dock is visible on an edge

- **WHEN** the Dock occupies the bottom, left, or right screen edge
- **THEN** Lunchpad excludes the Dock region from its interaction window, covers adjacent menu-bar corners, and keeps content clear of the occupied edge

#### Scenario: Dock is configured to auto-hide

- **WHEN** Lunchpad opens while the Dock is hidden and the user later reveals it
- **THEN** the Dock appears above the backdrop and the grid retains sufficient outer spacing to remain usable

#### Scenario: Screen has a notch or menu-bar safe area

- **WHEN** the active screen reports safe-area or menu-bar insets
- **THEN** Lunchpad positions search, grid, and page controls outside the obstructed area while extending the background through the top edge

#### Scenario: Display configuration changes while visible

- **WHEN** the resolution, arrangement, Dock, or menu-bar geometry of the presenting display changes while the launcher is visible
- **THEN** Lunchpad re-applies its window frames and grid layout to that display without changing the current page, folder, or search
- **AND** if the presenting display is disconnected, Lunchpad closes instead

### Requirement: Fixed paged grid

Lunchpad SHALL display root and folder contents in pages of at most 35 items arranged as seven columns by five rows.

#### Scenario: Content exceeds one page

- **WHEN** the current level contains more than 35 visible items
- **THEN** Lunchpad exposes page indicators and displays only the items belonging to the current page

#### Scenario: Page count changes

- **WHEN** searching or catalog synchronization reduces the available page count
- **THEN** Lunchpad clamps the current page to the last valid page

#### Scenario: Display is smaller than the classic grid

- **WHEN** the presenting display cannot fit the classic 120 by 112 point items, 128 point side margins, and standard vertical spacing
- **THEN** Lunchpad first reduces the side margins and vertical spacing, then scales items uniformly (to no less than 60 percent) so that all seven columns and five rows remain on screen without overlapping the search field or page indicator

### Requirement: Controlled page navigation

Lunchpad SHALL support two-finger horizontal swipes, background click-drag swipes, notched mouse
wheels, and page-indicator clicks without allowing one continuous gesture to skip multiple pages.
Plain directional arrow keys SHALL remain within the current page and MUST NOT change the current
page.

#### Scenario: User swipes left or right

- **WHEN** a two-finger horizontal swipe or a horizontal click-drag on the background moves the current page
- **THEN** the current page and its neighbors follow the pointer, rubber-banding past the first or last page
- **AND** on release Lunchpad turns one page when the travel reaches 18 percent of the pager width or the release velocity reaches 550 points per second, and otherwise settles back on the current page

#### Scenario: A new gesture starts while a page is settling

- **WHEN** the user presses or begins a new swipe before a released swipe finishes settling
- **THEN** Lunchpad commits the visible destination first and resolves the new input against that page

#### Scenario: Trackpad momentum continues

- **WHEN** momentum events follow a completed page turn
- **THEN** Lunchpad ignores them for paging so the gesture advances at most one page

#### Scenario: User scrolls vertically over Lunchpad

- **WHEN** a trackpad or other phase-bearing vertical scroll reaches the launcher window
- **THEN** Lunchpad consumes it without paging and without forwarding it to an underlying application

#### Scenario: User turns a notched mouse wheel

- **WHEN** a phase-less wheel event reaches the launcher window
- **THEN** Lunchpad turns at most one page per 0.45 seconds along the dominant axis, a single line-based notch being enough, toward the previous page for scrolling toward earlier content and the next page otherwise

#### Scenario: User clicks a page dot

- **WHEN** the user presses and releases within a page indicator's hit target
- **THEN** Lunchpad changes to that page without treating the click as a background dismissal

#### Scenario: User presses an arrow key at a page boundary

- **WHEN** an active item is at a row or column boundary and the user presses the arrow key pointing
  beyond that boundary
- **THEN** Lunchpad wraps item selection within the current page and leaves the current page index
  unchanged

### Requirement: Application search

Lunchpad SHALL filter applications by localized display name or bundle-provided search alias using
a trimmed, case-insensitive substring query. At the root level the query SHALL cover all discovered
applications; while a folder is open it SHALL cover only that folder's applications. Each matching
application SHALL appear once under its localized display name. Return or keypad Enter SHALL
activate the keyboard-active result when one exists and otherwise SHALL launch the first matching
application.

#### Scenario: User enters a query

- **WHEN** search text changes at the root level
- **THEN** Lunchpad resets to page zero and displays matching applications without folder wrappers

#### Scenario: User searches inside an open folder

- **WHEN** a folder is open and the user enters a query in the search field
- **THEN** Lunchpad resets to page zero and displays only the folder's applications that match the
  query, while the folder title remains visible

#### Scenario: Folder search is cleared when leaving the folder

- **WHEN** the user leaves a folder whose search field contains a query
- **THEN** Lunchpad clears the query and presents the complete root level

#### Scenario: Query matches the localized display name

- **WHEN** the trimmed query is a case-insensitive substring of an application's localized display
  name
- **THEN** Lunchpad includes that application in the search results

#### Scenario: Query matches a bundle-provided name alias

- **WHEN** an application is displayed as “计算器” with the bundle-provided search alias
  “Calculator” and the user searches for “calculator”
- **THEN** Lunchpad includes the application once and continues labeling it “计算器”

#### Scenario: More than one searchable name matches

- **WHEN** the query matches both an application's localized display name and one or more of its
  bundle-provided search aliases
- **THEN** Lunchpad includes that application only once in its existing catalog order

#### Scenario: Search has no results

- **WHEN** neither an application display name nor any of its bundle-provided search aliases
  contains the query
- **THEN** Lunchpad displays an empty-result message

#### Scenario: User submits a search before result navigation

- **WHEN** the search field is nonempty, no result is active, and the user presses Return or keypad
  Enter
- **THEN** Lunchpad launches the first matching application

#### Scenario: User submits an active search result

- **WHEN** the search field is nonempty, a result is active, and the user presses Return or keypad
  Enter
- **THEN** Lunchpad launches the active matching application instead of the first result

#### Scenario: User presses Escape while searching

- **WHEN** the search field contains text and receives a cancel command
- **THEN** Lunchpad clears the query before any later Escape leaves an open folder or closes the
  launcher

#### Scenario: User keeps typing within a query

- **WHEN** a nonempty query changes to another nonempty query
- **THEN** Lunchpad replaces the results without a crossfade, so fast typing does not flicker

### Requirement: Page-local keyboard item navigation

Lunchpad SHALL maintain at most one visibly active item in the current 7-by-5 grid page and SHALL
move that active item with plain directional arrow keys without selecting an unoccupied grid cell.
At the root level, visible items include applications and logical folders; search results and folder
contents contain applications.

#### Scenario: First arrow begins navigation without a search query

- **WHEN** the current page contains visible items, the trimmed search query is empty, no item is
  active, and the user presses any directional arrow key
- **THEN** Lunchpad visibly activates the first item on the current page without applying that
  direction as an additional movement

#### Scenario: Directional movement advances from an active item

- **WHEN** an item is active and the user presses a directional arrow key
- **THEN** Lunchpad activates the nearest occupied cell in that direction within the same row or
  column and deactivates the previous item

#### Scenario: Vertical movement wraps within a full page

- **WHEN** the item at row zero and column zero is active on a full 7-by-5 page and the user presses
  Up Arrow
- **THEN** Lunchpad activates the item at row four and column zero on the same page

#### Scenario: Horizontal movement wraps within a row

- **WHEN** an item in the first column is active and the user presses Left Arrow
- **THEN** Lunchpad wraps to the last occupied cell in the same row without changing pages

#### Scenario: Movement skips empty cells on a partial page

- **WHEN** wrapped movement encounters one or more unoccupied cells on a partially filled page
- **THEN** Lunchpad continues in the requested direction within the same row or column until it
  reaches an occupied cell, or retains the current item if no other occupied cell is reachable

#### Scenario: Empty page cannot create an active item

- **WHEN** the current page has no visible items and the user presses a directional arrow key
- **THEN** Lunchpad keeps the page unchanged and does not display an active item

#### Scenario: Down Arrow enters nonempty search results

- **WHEN** a trimmed search query is nonempty, matching applications are visible, no result is
  active, and the search field receives Down Arrow
- **THEN** Lunchpad activates the first visible search result without applying an additional
  downward movement

#### Scenario: Left arrow and non-trailing right arrow retain search caret control before navigation begins

- **WHEN** a trimmed search query is nonempty, no result is active, and the search field receives
  Left Arrow, or receives Right Arrow while the caret is not at the end of the query text
- **THEN** no result becomes active and the search field performs its normal caret movement

#### Scenario: Right arrow at the end of the query enters search results at the second item

- **WHEN** a trimmed search query is nonempty, no result is active, the caret is at the end of the
  query text, and the search field receives Right Arrow
- **THEN** Lunchpad activates the second visible search result, or the first visible result when
  only one result is visible

#### Scenario: Up Arrow does not enter nonempty search results

- **WHEN** a trimmed search query is nonempty, no result is active, and the search field receives Up
  Arrow
- **THEN** no result becomes active and keyboard focus remains in the search field

#### Scenario: All directions navigate after a search result becomes active

- **WHEN** a search result is active and the search field receives any directional arrow key
- **THEN** Lunchpad moves the active result according to the same page-local wrapping rules used
  without a search query

#### Scenario: Visible contents change

- **WHEN** presentation, paging, search input, folder navigation, or catalog reconciliation changes
  the visible contents of the grid
- **THEN** Lunchpad clears any prior active item so the next eligible arrow command starts from the
  first item of the current contents

### Requirement: Keyboard activation of the active item

Lunchpad SHALL activate the current keyboard-active item when the user presses Return or keypad
Enter, using the same application-launch and folder-entry behavior as release-based mouse
activation.

#### Scenario: User activates an application from the keyboard

- **WHEN** an application is active and the user presses Return or keypad Enter
- **THEN** Lunchpad hides immediately and requests that macOS launch that application exactly once

#### Scenario: User activates a logical folder from the keyboard

- **WHEN** a logical folder is active at the root level and the user presses Return or keypad Enter
- **THEN** Lunchpad enters that folder, keeps the launcher visible, and clears the prior root active
  item

#### Scenario: User presses Return without an active item or search

- **WHEN** no item is active, the trimmed search query is empty, and the user presses Return or
  keypad Enter
- **THEN** Lunchpad does not launch an application or enter a folder

### Requirement: Release-based click activation

Lunchpad SHALL activate an item only when mouse-down and mouse-up occur on the same item.

#### Scenario: Pointer leaves the pressed icon

- **WHEN** the user presses an icon, drags outside it, and releases elsewhere
- **THEN** Lunchpad cancels the activation

#### Scenario: User completes a normal click

- **WHEN** the user presses and releases on the same application or folder item
- **THEN** Lunchpad activates that item once on mouse-up

#### Scenario: User clicks root background

- **WHEN** mouse-down and mouse-up both occur on empty root-level space
- **THEN** Lunchpad closes

### Requirement: Presentation animation

Lunchpad SHALL animate presentation and dismissal with fixed-duration opacity transitions rather than a scale or radial expansion tied to gesture speed.

#### Scenario: A fast pinch activates Lunchpad

- **WHEN** the configured three- or four-finger gesture completes quickly
- **THEN** the launcher uses the same entrance duration as other activation methods

#### Scenario: Lunchpad closes

- **WHEN** any close path is invoked
- **THEN** the grid and full-screen backdrop fade out before their reusable windows are hidden

### Requirement: Pointer-screen presentation

Lunchpad SHALL sample the global pointer location when a recognized configured-finger inward pinch,
the global hot key, the status item, or its Show Lunchpad menu action activates the hidden launcher,
and SHALL present the complete launcher on the connected screen containing that point. The interaction window, backdrop, menu-bar coverage, Dock exclusion, safe
area layout, and grid layout SHALL all use the same selected screen for that presentation. If no
connected screen contains the sampled point, Lunchpad SHALL fall back to the main screen.

#### Scenario: Pointer is on a non-main display when pinch completes

- **WHEN** the launcher is hidden, the pointer is within a connected non-main display, and a
  recognized configured-finger inward pinch completes
- **THEN** Lunchpad presents its interaction and supporting windows on that non-main display

#### Scenario: Pointer is on the main display when pinch completes

- **WHEN** the launcher is hidden, the pointer is within the main display, and a recognized
  configured-finger inward pinch completes
- **THEN** Lunchpad presents the complete launcher on the main display

#### Scenario: Pointer does not match a connected screen

- **WHEN** a recognized configured-finger inward pinch activates Lunchpad while the sampled global
  pointer location is outside every currently reported screen frame
- **THEN** Lunchpad presents on the main screen without terminating or showing launcher-owned
  windows on different screens

#### Scenario: Hot key is pressed with the pointer on another display

- **WHEN** the launcher is hidden, the pointer is within a connected non-main display, and the user presses the global hot key
- **THEN** Lunchpad presents its interaction and supporting windows on that display

#### Scenario: Pointer moves after presentation begins

- **WHEN** pinch activation selects a screen and the pointer subsequently moves to another display
  during the opening animation
- **THEN** all launcher-owned windows remain on the originally selected screen for that
  presentation

### Requirement: Root page persistence across presentations

Lunchpad SHALL persist the last-viewed root-level page index and the time at which it was saved, and
SHALL restore that page on the next presentation when the saved time is within a bounded expiry. The
saved page SHALL be clamped to the currently valid page count on restore. When the saved value is
missing, invalid, or older than the expiry, Lunchpad SHALL present the first page. Only the
root-level page SHALL be persisted; folder pages remain transient.

#### Scenario: Reopen within the expiry restores the saved page

- **WHEN** the user pages to the second root page, closes Lunchpad, and reopens it a few seconds later
- **THEN** Lunchpad presents the second page instead of the first page

#### Scenario: Reopen after the expiry resets to the first page

- **WHEN** the saved root page is older than the expiry window at the time Lunchpad is shown
- **THEN** Lunchpad presents the first page

#### Scenario: Saved page exceeds the current page count

- **WHEN** Lunchpad is shown and the persisted page index is greater than the last valid page because
  applications were removed since the page was saved
- **THEN** Lunchpad clamps the restored page to the last valid page

#### Scenario: No saved page exists

- **WHEN** Lunchpad is shown for the first time or after stored data was cleared
- **THEN** Lunchpad presents the first page

#### Scenario: Stored page data is invalid

- **WHEN** the persisted page index or saved time is missing, the page index is negative, or the
  stored value is otherwise invalid
- **THEN** Lunchpad falls back to the first page without terminating or discarding unrelated valid
  preferences

#### Scenario: Closing inside a folder persists the root page

- **WHEN** the user enters a folder, hides Lunchpad, and reopens it within the expiry
- **THEN** Lunchpad presents the root page the user was on before entering the folder, not the
  folder's internal page

#### Scenario: Search result page is not persisted

- **WHEN** the user pages through multi-page search results and closes Lunchpad, then reopens it
- **THEN** Lunchpad clears the search and presents the first root page, not the previously viewed
  search-results page

#### Scenario: Persistence survives a process restart

- **WHEN** Lunchpad is quit and relaunched within the expiry window after a page was saved
- **THEN** the relaunched process restores the saved root page

### Requirement: Search field keyboard focus

The search field SHALL hold keyboard focus whenever the launcher is visible and no folder title is
being renamed, so that typing always searches the current level.

#### Scenario: Launcher is presented

- **WHEN** the launcher is presented through any activation method
- **THEN** typing enters text into the search field

#### Scenario: User leaves a folder

- **WHEN** the user enters a folder, leaves it, and starts typing
- **THEN** the typed text enters the search field and filters the root level

#### Scenario: Folder rename ends

- **WHEN** a folder title rename is committed or abandoned
- **THEN** keyboard focus returns to the search field

#### Scenario: Focus was lost

- **WHEN** the search field does not hold keyboard focus and the user types a printable character
  without the Command or Control modifier
- **THEN** Lunchpad moves focus to the search field and delivers that keystroke to it, including
  through an active input method

### Requirement: Uniform page-turn motion

Every page turn SHALL slide whole pages across the full launcher width, using the same pager for
finger swipes, trackpad swipes, page-indicator clicks, notched mouse wheels, and drag-edge turns.
Page snapshots SHALL render each item's icon and name with the same position, line count, and
truncation as the grid cell it stands in for.

#### Scenario: User clicks a page dot or turns a notched wheel

- **WHEN** a page-indicator click or a discrete wheel turn changes the page
- **THEN** the current page slides out across the full width while the destination page slides in
  beside it, and the destination page is interactive as soon as the animation ends

#### Scenario: User jumps to a non-adjacent page

- **WHEN** the user clicks a page dot more than one page away from the current page
- **THEN** the destination page slides in directly beside the current page without showing the
  pages in between

#### Scenario: Page turns during an icon drag

- **WHEN** a drag-edge dwell turns the page while an icon is being dragged
- **THEN** the pages slide underneath the floating dragged icon, and the dragged item does not
  appear a second time in the sliding snapshot

#### Scenario: Long application name during a swipe

- **WHEN** an application name wraps onto two lines in its grid cell and the user starts swiping
- **THEN** the swipe snapshot shows the same two lines in the same position, so the name does not
  change when the swipe begins or settles

#### Scenario: Swipe is released

- **WHEN** a finger or trackpad swipe is released
- **THEN** the pages continue at the release speed toward the committed destination and decelerate
  to rest, instead of jumping to a fixed-speed animation
