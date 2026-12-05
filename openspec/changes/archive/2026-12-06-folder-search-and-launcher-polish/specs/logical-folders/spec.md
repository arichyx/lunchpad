## MODIFIED Requirements

### Requirement: Full-page folder navigation

Opening a folder SHALL replace the root page with the folder's paged application contents rather than presenting a floating overlay.

#### Scenario: User opens a folder

- **WHEN** a root-level folder item is activated
- **THEN** Lunchpad saves the current root page, keeps the search field visible with an empty
  query scoped to the folder, shows the folder title below the search field, and opens the folder
  at page zero

#### Scenario: Folder title needs room on a small display

- **WHEN** a folder is open on a display that cannot fit the search field, folder title, and
  classic grid at standard spacing
- **THEN** Lunchpad reduces spacing and then item size for the folder page so that the search
  field, title, grid, and page indicator do not overlap

#### Scenario: User exits a folder

- **WHEN** the user presses Escape with an empty query or clicks empty space while a folder is open
- **THEN** Lunchpad returns to the previously visible root page instead of closing

#### Scenario: Open folder disappears during synchronization

- **WHEN** a catalog refresh no longer contains the currently open folder
- **THEN** Lunchpad returns to the root level and keeps the launcher visible
