## ADDED Requirements

### Requirement: Activation during dismissal

An activation that arrives while the launcher is fading out SHALL present the launcher again
instead of being ignored.

#### Scenario: Hot key is pressed during the close fade

- **WHEN** the launcher is fading out after any dismissal and the user presses the global hot key
- **THEN** Lunchpad presents the launcher again with its normal entrance animation

#### Scenario: Pinch or status item activates during the close fade

- **WHEN** the launcher is fading out and the configured gesture, status item, or Show Lunchpad menu
  action activates it
- **THEN** Lunchpad presents the launcher on the pointer's screen and the earlier dismissal does not
  hide it afterward
