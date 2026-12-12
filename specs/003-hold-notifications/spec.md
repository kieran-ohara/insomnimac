# Feature Specification: Notify when a hold starts or ends

**Feature Branch**: `main`

**Created**: 2026-12-12

**Status**: Draft

**Input**: User description: "notify on the Mac whenever a hold starts or ends (from the iPad, or by running out), with a preference to turn these notifications on or off"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Be told when a hold starts or ends (Priority: P1)

Someone at the Mac, or watching its screen from the iPad, wants to know the
moment the Mac starts or stops being held awake, without watching the menu
bar. A notification tells them, and says how the hold ended.

**Why this priority**: It is the feature: a change in the hold is announced
rather than having to be noticed.

**Independent Test**: With notifications on, hold from the iPad, renew, then
release; separately, let a short hold run out. Each produces a notification
saying what happened.

**Acceptance Scenarios**:

1. **Given** notifications are on and no hold is in force, **When** a hold
   arrives from the iPad, **Then** a notification says a hold has started and
   when it ends.
2. **Given** notifications are on and a hold is in force, **When** it is
   renewed, **Then** a notification gives the new time it ends.
3. **Given** notifications are on and a hold is in force, **When** a release
   arrives, **Then** a notification says the hold was released.
4. **Given** notifications are on and a hold is in force, **When** it reaches
   its time limit, **Then** a notification says the hold ran out.

---

### User Story 2 - Turn the notifications on or off (Priority: P2)

Someone who finds the notifications distracting turns them off, and turns
them back on later, in macOS's own notification settings, where insomnimac
is listed like any other app.

**Why this priority**: The notifications are useful only while they are
wanted; the hold itself works either way.

**Independent Test**: Turn insomnimac's notifications off in macOS's
notification settings, hold and release from the iPad, then turn them on and
hold again.

**Acceptance Scenarios**:

1. **Given** insomnimac has started on this Mac, **When** someone opens
   macOS's notification settings, **Then** insomnimac is listed there.
2. **Given** notifications are on, **When** they are turned off there and a
   hold then starts and ends, **Then** both pass silently.
3. **Given** notifications are off, **When** they are turned on there and a
   hold starts, **Then** a notification says so.

---

### Edge Cases

- Changes within about a second of each other may merge: a hold and its
  release may give no notification, a release followed by a new hold may
  read as a renewal, and two renewals may give one notification with the
  later time. Whether they merge depends on where they fall against the
  once-a-second check.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The first time insomnimac starts, it MUST ask macOS for
  permission to notify, so that notifications are on unless that is
  declined.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: With notifications on, every hold start, renewal, release and
  run-out more than about a second apart from the last change produces
  exactly one notification within 2 seconds.

## Assumptions

- Times in notifications read as they do in the iPad's replies and the menu
  bar icon's menu.
