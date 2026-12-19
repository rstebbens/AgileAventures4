# Progression ownership

| Owner | Durable facts | Transient details |
|---|---|---|
| GameState | priorities, QA, unlocked chapters, objectives, inventory, Sales and warehouse commitments, Finance topics, outcomes and retention route | none |
| Chapter controllers | derive available topics from state | lines, callbacks, active branch and movement |
| Rooms | derive props and interactions from chapter data | nodes, transforms and materials |
| Simulation in GameState | days, modifiers, hires, fractional carry and completed daily history | production cutaway belongs to presenter |

Finance controller properties expose live state dictionaries for existing readers. The retention route survives later outcomes. The last outcome is a summary only. Martin's next conversation is derived on interaction. Rebuilding presentation does not replay a commitment. Start a fresh run with a new state. Debug checkpoints use the same chapter decisions and QA accounting as normal play.

## Checking changes

Run godot --headless --script tests/narrative_validator.gd and the full chapter regression. The existing CI invokes both. The former checks content, runs progression_regression.gd against real state predicates, and explores the bounded projection in progression_graph.gd. Add a step with a unique ID, required facts, granted facts and optional consumed facts for each new milestone. Mark single-use opportunities with once. Add a negative fixture and a real predicate probe for each new dependency. The graph explores combinations, then traces backwards from supported objectives or explicit endings. A route can leave a loop. A loop alone cannot satisfy an objective. Exceeding the state budget fails with unknown coverage.

This is a manually maintained abstraction of the implemented objectives through report handover. It does not parse arbitrary GDScript, model all timing or prove that a player can physically reach each scene object. The runtime regression covers actual department exits, including nested markers. The pending returns objective (#100) remains outside the completed milestone set. Recruitment still requires more days than ordinary interactions supply (#93). Add time transitions and maturity goals when that clock is implemented. The route probes use setup checkpoints, not full simulated playthroughs (#106).

## Interaction precedence

Scripted locks and paused sessions precede navigation, explicit equipped actions and scanner handling. Chapter providers rebuild candidates from state. Highest eligible priority wins, ties retain authored order for menus. Keep recurring topics alongside ordinary choices so they cannot hide them. Supply a reason for blocked candidates. Martin's existing single-route flow derives from cumulative milestones. Helen and Priya have ordered menus. Exhausted Finance uses a neutral interaction hint and exits immediately, preserving the existing dialogue lifecycle. Future topics (#90–97) must register with these providers and add order tests before shipping.

State checks are read-only at stable QA, Finance, warehouse, report, Sales and shared-day boundaries in debug builds. A history row is a completed shared production day. Chapter 1 creates the initial batch without a day and Chapter 2 accounts for one additional day outside that history.

## Inspecting a stuck interaction

In a debug build press F6, or F5 then Inspect game state. The game pauses.
Note the room, phase, equipped item, remaining days and candidate reasons.
An eligible topic still requires being in the relevant room. A paused dialogue
or equipped scanner can take precedence. Check the event sequence and state
failures, then close with F6, Escape or Close. Reopen for a fresh snapshot.
The report uses an isolated destination for notebook objective calculations.
The inspector is only mounted in debug builds.

GameState.intervention_status() returns fresh rows keyed by modifier ID or
hire index. Times are zero-based elapsed days. Start is inclusive and end
exclusive. A production tick uses the rates at its start, records the day's
output, increments elapsed_days, then records activation for the following
run. Display days and event days start at 1. next_milestone() returns all IDs
tied at the next future boundary, or days = -1 if none. Learning changes
capacity continuously between arrival and full effectiveness. Querying
never advances time. Use production_snapshot() for expected rates, and
production_history for actual rounded output. Future training and returns
can use the same schedule without changing the clock.

For a failure report, JSON.stringify(state.trace.snapshot()) gives a detached
array of sequence, day, source, kind, before and after. status changes use the
modifier ID as source and include its selected route in the payload. Native
strategy vectors stringify as Godot vector text. The inspector shows the last
12 events. Only the latest 512 records survive in memory, with monotonic IDs
until a new GameState starts. No automatic persistence, telemetry or personal
identifiers. The log is diagnostic and is never used to reconstruct state.
