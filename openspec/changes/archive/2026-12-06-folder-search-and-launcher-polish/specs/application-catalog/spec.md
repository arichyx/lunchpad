## MODIFIED Requirements

### Requirement: Stable filesystem synchronization

Lunchpad SHALL treat FSEvents as invalidation signals and SHALL reconcile the catalog only after the application filesystem reaches a stable state.

#### Scenario: A copy produces repeated writes

- **WHEN** one install, move, replacement, or removal produces a burst of filesystem events
- **THEN** Lunchpad waits for a quiet period and two identical bundle snapshots before reconciling the catalog

#### Scenario: Events arrive during reconciliation

- **WHEN** a newer filesystem event arrives while a scan is in progress
- **THEN** Lunchpad discards the stale scan result and performs stability checking for the newer event generation

#### Scenario: FSEvents reports dropped history

- **WHEN** FSEvents reports dropped events, wrapped identifiers, or a required subtree rescan
- **THEN** Lunchpad performs a recovery scan and refreshes every application icon

#### Scenario: An application is removed or replaced in place

- **WHEN** an application bundle is removed, or replaced by a bundle at the same path, and FSEvents
  reports only the containing directory
- **THEN** Lunchpad refreshes the icons of the bundles whose stable snapshot fingerprints were
  added, removed, or changed, and keeps every other cached icon

#### Scenario: An icon is refreshed

- **WHEN** an application's icon must be refreshed
- **THEN** Lunchpad keeps showing the previous icon until the replacement has loaded off the main
  thread, then updates every visible occurrence of that icon in place

#### Scenario: A monitored root moves or disappears

- **WHEN** FSEvents reports that a watched root changed
- **THEN** Lunchpad rebuilds the stream from the nearest existing ancestor and performs a recovery scan

#### Scenario: A missing root is watched through an ancestor

- **GIVEN** `~/Applications` does not exist, so Lunchpad watches the home directory
- **WHEN** an unrelated file directly in that ancestor changes, such as a shell history file
- **THEN** Lunchpad ignores the event without scanning, writing the layout database, or invalidating icons

#### Scenario: A missing root appears

- **GIVEN** a root is watched through an existing ancestor
- **WHEN** the root directory is created or removed
- **THEN** Lunchpad rebuilds the stream from the nearest existing directory and performs a recovery scan

## ADDED Requirements

### Requirement: Uninterrupted background refresh

A background catalog refresh SHALL NOT interrupt an interaction that is in progress in the visible
launcher.

#### Scenario: Refresh arrives during an interaction

- **WHEN** a background catalog refresh completes while the user is pressing or dragging an icon,
  swiping, or watching a page settle or slide
- **THEN** Lunchpad keeps the interaction running and applies the newest pending refresh once the
  interaction has ended

#### Scenario: Refresh does not change the presented catalog

- **WHEN** a background catalog refresh produces the same applications, names, paths, folders, and
  search aliases that are already presented
- **THEN** Lunchpad refreshes only the affected icons in place and keeps the current page, the
  keyboard-active item, and any gesture unchanged

#### Scenario: User edit follows a deferred refresh

- **WHEN** a drag commit, folder rename, folder deletion, or preference change updates the
  presented catalog while a background refresh is pending
- **THEN** Lunchpad applies the user edit immediately and also performs the pending refresh's icon
  updates
