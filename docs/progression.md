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
