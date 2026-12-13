# Feature Specification: Release the hold from the menu bar

**Feature Branch**: `main`

**Created**: 2026-12-13

**Status**: Draft

**Input**: User description: "i'd like to allow users on the mac app to release the hold if there is one active via the status bar"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Release the hold from the Mac (Priority: P1)

Someone sitting at the Mac, or driving it from the iPad, has finished and
wants the Mac to go back to sleeping when idle, without reaching for the
iPad's release shortcut. The menu bar icon's menu offers to release the hold
while one is on.

**Why this priority**: It is the whole feature: ending a hold from where the
hold is already shown.

**Independent Test**: Hold from the iPad, open the icon's menu, choose to
release, and see the icon change to off and the Mac sleep when idle.

**Acceptance Scenarios**:

1. **Given** a hold is on, **When** someone opens the icon's menu, **Then** it
   offers to release the hold, beneath the line saying when the hold ends.
2. **Given** a hold is on, **When** someone chooses to release it from the
   menu, **Then** the hold ends: the icon shows the hold is off within 2
   seconds, and a release notification appears as it does for a release from
   the iPad.
3. **Given** no hold is on, or the last one ran out, **When** someone opens
   the icon's menu, **Then** it shows only the line saying there is no hold.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Releasing from the menu MUST end the hold exactly as a release
  from the iPad does.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A hold can be released from the Mac in two clicks: one to open
  the menu, one to release.

## Assumptions

- Releasing takes effect at once, with no confirmation; a hold is quick to
  start again from the iPad.
