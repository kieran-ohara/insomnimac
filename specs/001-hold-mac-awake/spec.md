# Feature Specification: Hold a Mac awake on request

**Feature Branch**: `main`

**Created**: 2026-12-12

**Status**: Draft

**Input**: User description: "A small listener that keeps a Mac awake when asked, and lets it sleep again when told, so a Mac that sleeps by default stays reachable over Tailscale only while someone is using it from elsewhere, such as an iPad."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Keep the Mac awake while working on it remotely (Priority: P1)

Someone away from the Mac, working from an iPad, has just woken it and wants
to work on it. With one tap in the iPad's Shortcuts app they ask the Mac to
stay awake, so it does not drop off the tailnet partway through their work.

**Why this priority**: This is the reason the project exists. Without it the
Mac falls asleep when idle and the remote session is lost.

**Independent Test**: Send a hold from the iPad, leave the Mac untouched for
longer than its normal idle-sleep time, and confirm it is still reachable over
the tailnet.

**Acceptance Scenarios**:

1. **Given** the Mac is awake and no hold is in force, **When** the iPad sends
   a hold, **Then** the iPad is told the hold is in place and the time it
   ends, and the Mac stays awake past its normal idle-sleep time.
2. **Given** a hold is in force, **When** the iPad sends another hold,
   **Then** the time limit restarts from that moment and the iPad is told the
   hold is in place and its new end time.
3. **Given** the Mac has restarted and its user has logged in, **When** the
   iPad sends a hold, **Then** the hold is accepted without anyone having
   started anything on the Mac by hand.

---

### User Story 2 - Let the Mac sleep again when finished (Priority: P2)

When the remote work is done, the person taps once on the iPad to end the
hold, and the Mac goes back to sleeping when idle.

**Why this priority**: The aim is a Mac that sleeps by default. Without a
release, the Mac stays awake until the time limit runs out.

**Independent Test**: With a hold in force, send a release from the iPad and
confirm the Mac sleeps after its normal idle time.

**Acceptance Scenarios**:

1. **Given** a hold is in force, **When** the iPad sends a release, **Then**
   the iPad is told the hold has ended and the Mac sleeps after its normal
   idle time.
2. **Given** no hold is in force, **When** the iPad sends a release, **Then**
   the iPad is told there is no hold, and the Mac carries on as before.

---

### User Story 3 - A forgotten hold ends by itself (Priority: P3)

The person forgets to release, or the release never arrives because the iPad
lost its connection. The hold ends by itself once its time limit passes, and
the Mac sleeps when idle.

**Why this priority**: A hold that is never released must not keep the Mac
awake for good. It is a safety net behind the release.

**Independent Test**: Send a hold, send nothing further, and confirm the Mac
sleeps after the time limit plus its normal idle time.

**Acceptance Scenarios**:

1. **Given** a hold was sent and neither a release nor a further hold has
   followed, **When** the time limit passes, **Then** the hold ends and the
   Mac sleeps after its normal idle time.

---

### Edge Cases

- The listener stops or restarts while a hold is in force: the hold ends with
  it, and the Mac goes back to sleeping when idle.
- Someone puts the Mac to sleep deliberately while a hold is in force: the Mac
  sleeps. A hold stops only idle sleep.
- Two devices on the tailnet send holds: there is one hold, and each hold
  restarts its time limit. A release from either device ends it.
- A request that is neither a hold nor a release: it is refused, and any hold
  in force is unchanged.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The listener MUST accept requests only from devices on the Mac's
  tailnet. Being on the tailnet is all a request needs to be accepted.
- **FR-002**: The listener MUST offer exactly two actions: hold and release.
- **FR-003**: Each action MUST be sendable from the iPad's built-in Shortcuts
  app in a single step, with no app to install on the iPad.
- **FR-004**: Every hold MUST have a time limit of 8 hours.
- **FR-005**: The listener MUST start by itself when the Mac's user logs in.
- **FR-006**: The listener MUST run, and hold the Mac awake, without
  administrator rights.

### Key Entities

- **Hold**: a request in force that keeps the Mac from sleeping when idle.
  There is at most one. It has a moment it ends, which each hold request moves
  to the time limit from now; a release or reaching that moment ends it.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A hold or a release takes one tap on the iPad, and the iPad shows
  the outcome within 2 seconds.
- **SC-002**: While a hold is in force, the Mac stays reachable over the
  tailnet for the whole of its time limit with no input at the Mac.
- **SC-003**: After a release, the Mac sleeps within its normal idle-sleep
  time, every time.
- **SC-004**: Every hold that is never released ends within its time limit,
  every time.
- **SC-005**: Every request from a device not on the tailnet is refused.

## Assumptions

- The Mac is a desktop that stays on mains power.
- The Mac is used by one person, who is also the only person sending holds and
  releases.
- A hold keeps the Mac itself awake; the display may still sleep, since
  remote work does not need it.
- Waking a sleeping Mac is done by a Wake-on-LAN packet from an always-on
  device on the Mac's local network, set up outside this project. The Mac has
  "Wake for network access" turned on.
- The Mac and the iPad are both on the same tailnet.
- How the listener is installed and updated is decided in planning.
