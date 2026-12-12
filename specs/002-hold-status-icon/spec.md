# Feature Specification: Show whether a hold is on in the menu bar

**Feature Branch**: `main`

**Created**: 2026-12-12

**Status**: Draft

**Input**: User description: "status bar icon showing if a hold is on or off"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - See at a glance whether the Mac is being held awake (Priority: P1)

Someone looking at the Mac's screen, in person or from the iPad over screen
sharing, wants to know whether a hold is keeping the Mac awake without
sending anything. An icon in the menu bar shows whether a hold is on or off.

**Why this priority**: Today the only way to find out is to send a hold or
release and read the reply, which changes the state being asked about. Seeing
it is the whole feature.

**Independent Test**: With the listener running and no hold, look at the menu
bar; send a hold from the iPad and look again; send a release and look again.

**Acceptance Scenarios**:

1. **Given** the listener is running and no hold is in force, **When** someone
   looks at the menu bar, **Then** the icon shows that the hold is off.
2. **Given** the icon shows the hold is off, **When** a hold arrives from the
   iPad, **Then** the icon shows that the hold is on.
3. **Given** the icon shows the hold is on, **When** a release arrives,
   **Then** the icon shows that the hold is off.
4. **Given** the icon shows the hold is on, **When** the hold reaches its time
   limit with no release, **Then** the icon shows that the hold is off.
5. **Given** the Mac's user has just logged in, **When** the listener has
   started, **Then** the icon is in the menu bar showing the hold is off.

---

### User Story 2 - See when the hold ends (Priority: P2)

Someone at the Mac sees a hold is on and wants to know how long the Mac will
stay awake, without reaching for the iPad. Clicking the icon tells them when
the hold ends.

**Why this priority**: On and off answers the first question; when it ends
answers the next one, but the icon is useful without it.

**Independent Test**: Send a hold from the iPad, click the icon and compare
with the time the iPad was told; release, click again.

**Acceptance Scenarios**:

1. **Given** a hold is on, **When** someone clicks the icon, **Then** they
   are told the time the hold ends, the same time the iPad was told.
2. **Given** a hold is on, **When** it is renewed and someone clicks the
   icon, **Then** they are told the renewed hold's end time.
3. **Given** the hold is off, **When** someone clicks the icon, **Then** they
   are told there is no hold.

---

### Edge Cases

- A hold is renewed while one is in force: the icon stays on.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The icon MUST tell on from off by its shape, not by colour
  alone.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Someone glancing at the menu bar can tell whether a hold is on
  in under a second, in both light and dark menu bars.
- **SC-002**: After every hold, release or expiry, the icon matches the hold's
  state within 2 seconds, every time.

## Assumptions

- The icon is shown while the Mac's user is logged in, which is when the
  listener runs.
- The icon shows the state of the hold the listener keeps, not holds other
  apps take on the Mac.
