---
id: SYS-06
title: Telemetry & Remote Config
status: Built
depends_on: [SYS-01, SYS-02]
---
## Story
As the studio, we learn where players quit and what they buy so we can tune without app updates.

## Rules
1. An event-logging interface: event name plus parameters.
2. Events: tutorial step, race start, race finish, purchase, roulette spin, stuck / crash, app start.
3. Phase 9 is local only: events go to a rotating log file (user://telemetry.log, size-capped). No network code and no SDK.
4. A consent toggle in Settings (default off). With consent off nothing is written.
5. The remote backend and remote config plug in at one marked hook (Telemetry.remote_sink) in Phase 10.
Tunables: data/settings.json → telemetry

## Acceptance
- GIVEN consent off
  THEN no event is written
- GIVEN consent on
  THEN each listed event is logged with its parameters
- GIVEN the log passes its size cap
  THEN it rotates and the old file count stays capped

## Open questions
(none)
