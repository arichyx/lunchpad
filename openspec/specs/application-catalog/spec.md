# Application Catalog Specification

## Purpose

Define how Lunchpad discovers installed applications, chooses their displayed identity, and
keeps the visible catalog synchronized with filesystem changes without exposing incomplete app
copies.

## Requirements

### Requirement: Application discovery roots

Lunchpad SHALL discover application bundles recursively under `~/Applications`, `/Applications`, and `/System/Applications` when those roots exist.

#### Scenario: Discover an installed application

- **WHEN** a valid `.app` bundle exists below a configured application root
- **THEN** Lunchpad includes the application in its catalog regardless of intermediate Finder directories

#### Scenario: Ignore nested package contents

- **WHEN** an application bundle contains nested directories or nested bundles
- **THEN** Lunchpad treats the outer `.app` as one application and does not expose its package contents as independent root items

### Requirement: Complete bundle validation

Lunchpad SHALL expose an application only after its Info.plist identifies a main executable and that executable exists on disk. A macOS bundle keeps both under `Contents/`; an iOS or iPadOS app installed on Apple Silicon keeps both at the root of the flat bundle that its `WrappedBundle` symlink references.

#### Scenario: App copy is still in progress

- **WHEN** Finder has created a `.app` directory but its Info.plist or main executable is not yet present
- **THEN** Lunchpad excludes it from the catalog until a later stable scan finds a complete bundle

#### Scenario: Wrapped iOS application is installed

- **WHEN** a `.app` wrapper contains a `WrappedBundle` symlink to a complete flat iOS bundle
- **THEN** Lunchpad includes the outer wrapper as the application, using the inner bundle's identifier and localized name

### Requirement: Stable application identity

Lunchpad SHALL identify an application by its lowercased bundle identifier when available and by its canonical filesystem path otherwise.

#### Scenario: Application moves without changing bundle identifier

- **WHEN** a previously known application is discovered at a new path with the same bundle identifier
- **THEN** Lunchpad updates its path and preserves the existing logical layout identity

#### Scenario: Duplicate discovery

- **WHEN** multiple discovered paths resolve to the same application identity
- **THEN** Lunchpad includes that identity only once in the reconciled catalog

### Requirement: Localized application names

Lunchpad SHALL display the application name for the user's preferred language when the bundle provides localized metadata.

#### Scenario: Localized InfoPlist table is available

- **WHEN** the application provides a preferred-language `InfoPlist.loctable` or `InfoPlist.strings` value
- **THEN** Lunchpad uses its localized `CFBundleDisplayName` or `CFBundleName`

#### Scenario: Localized metadata is unavailable

- **WHEN** no localized Info.plist name can be resolved
- **THEN** Lunchpad falls back through the localized filesystem name, raw bundle display name, raw bundle name, and filename without the `.app` extension

### Requirement: Bundle-provided application search aliases

Lunchpad SHALL retain each application's nonempty raw `CFBundleDisplayName` and `CFBundleName` as
deduplicated search aliases without changing the localized name displayed to the user.

#### Scenario: Localized and raw bundle names differ

- **WHEN** an application resolves to the localized display name “计算器” and its raw bundle name is
  “Calculator”
- **THEN** Lunchpad retains “Calculator” as a search alias and continues displaying “计算器”

#### Scenario: Raw bundle names duplicate the displayed name or each other

- **WHEN** an application's raw bundle display name and bundle name are empty or duplicate another
  searchable name case-insensitively
- **THEN** Lunchpad ignores the empty or duplicate values instead of retaining redundant aliases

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

### Requirement: Nonfatal catalog failure

Catalog or layout persistence failures SHALL NOT terminate the resident Lunchpad process.

#### Scenario: SQLite is unavailable during initial loading

- **WHEN** the layout database cannot be opened or reconciled
- **THEN** Lunchpad displays a flat application catalog without inferred logical folders

#### Scenario: A background reconciliation fails

- **WHEN** a later catalog refresh encounters an error
- **THEN** Lunchpad preserves the current interface and waits for a subsequent filesystem event to retry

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
