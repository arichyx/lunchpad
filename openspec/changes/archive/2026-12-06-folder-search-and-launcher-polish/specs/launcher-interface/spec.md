## MODIFIED Requirements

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

## ADDED Requirements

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
