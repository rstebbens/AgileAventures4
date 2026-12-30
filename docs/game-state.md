# Game state and production modifiers

`scenes/game_state.gd` creates the state components and delegates the established
chapter action methods. It contains no department decisions or production formulae.
Each component owns its own mutable fields. Components receive GameState only for
the duration of a cross-component operation; they do not retain a parent reference.

## Where to look

| Responsibility | File | Example state access |
| --- | --- | --- |
| Production clock, QA, accepted/rejected totals and forecasts | [production_state.gd](../scenes/state/production_state.gd) | `state.production.modifiers` |
| Recruitment, training, productivity and novice quality | [workforce_state.gd](../scenes/state/workforce_state.gd) | `state.workforce.hires` |
| Inventory and equipment | [inventory_state.gd](../scenes/state/inventory_state.gd) | `state.inventory.items` |
| Chapter unlocks and objectives | [progress_state.gd](../scenes/state/progress_state.gd) | `state.progress.objectives` |
| Strategic priorities, autonomy and decision history | [strategy_state.gd](../scenes/state/strategy_state.gd) | `state.strategy.priorities` |
| Warehouse layout commitments and realised wait times | [warehouse_state.gd](../scenes/state/warehouse_state.gd) | `state.warehouse.commitment` |
| Finance outcomes, retention and commission | [finance_state.gd](../scenes/state/finance_state.gd) | `state.finance.outcomes` |
| Sales requirements and handoff | [sales_state.gd](../scenes/state/sales_state.gd) | `state.sales.commitment` |
| Returns report and process | [returns_state.gd](../scenes/state/returns_state.gd) | `state.returns.stage` |
| Safety reporting and worker suggestions | [improvements_state.gd](../scenes/state/improvements_state.gd) | `state.improvements.suggestion_outcomes` |

Existing chapter commands such as `state.commit_finance(...)`,
`state.advance_production_day()` and `state.collect_item(...)` remain available.
Reads and fixture setup now name the component explicitly. There is no second
copy of a field and no hidden property forwarding.

## Where to change gameplay values

Open [default_game_rules.tres](../scenes/state/default_game_rules.tres) in Godot's
FileSystem dock and edit its Inspector properties. This native Resource groups
shared settings for production, delivery, inventory, recruitment, warehouse wait
times, commission, returns overhead and historical safety incidents.
[game_rules.gd](../scenes/state/game_rules.gd) declares the exported properties and
their defaults. Treat the resource as shared configuration, not mutable session
state. Change configuration between sessions; persisted games do not contain a
copy of the rule resource.

Authored decision effects retain their existing owners:

| Decision | Values come from |
| --- | --- |
| Initial factory investigation and accepted QA count | `content/chapter_02.json` |
| Factory training or learning through experience | `content/factory_training.json` |
| Warehouse layout effects and disruption | `content/warehouse_conversation.json` |
| Sales collaboration and handoff | `content/sales_conversation.json` |
| Worker suggestions | `content/chapter_04.json` |

These files remain the implementation data; AA4_Narrative remains authoritative
for agreed narrative and consequences. Editing configuration does not authorise a
new consequence. Initial QA batch size and review batch bounds remain named code
constants because their scenes, authored outcomes and controls define those sizes.
Probability limits and floating-point rounding tolerance are mathematical bounds,
not gameplay bonuses.

## How modifiers contribute

[interventions.gd](../scenes/interventions.gd) schedules every capacity/quality
modifier in `state.production.modifiers` under a stable identifier. Each entry has
a source, commitment day, start day, end day, capacity multiplier and quality delta.

- Capacity multipliers multiply independently. `1.15` means 15% more output.
- Quality deltas add percentage points. `0.15` means +15 points, not a relative 15%.
- A modifier starts inclusively and ends exclusively. An end of `-1` is permanent.
- Pending and finished modifiers remain inspectable but contribute no current effect.
- Recruitment adds effective workforce capacity and its own output-weighted quality
  factor; it is not another blanket quality bonus.

`production_state.gd` calculates the current rate in this order:

1. Read the explicit positive `baseline_pass_rate` through `baseline_acceptance()`. Legacy states retain positive QA-derived rates; zero-result samples use the configured positive fallback.
2. Add active quality deltas and clamp the result to 0–100%.
3. Apply the current workforce quality factor.
4. Multiply by daily capacity to obtain expected good bikes per day.

Committing a day uses the effects active at the start of that day. Fractional
production and acceptance carry forward, so repeated small batches do not lose
bikes to rounding. The clock advances after the batch is recorded; arrival,
training and expiry boundaries affect the following batch. Forecasts use the same
rates and never enter production history.

For any terminal Chapter 2 outcome, edit `baseline_pass_rate` in
`content/chapter_02.json` to tune future production. Every terminal choice must author
a finite value greater than zero and no higher than one. The Speed “Don't drop
quality” choice and both Cost cheaper-components responses start at `0.55` (55%).
The separate `accepted: 0` remains the historical result of the initial three-bike
QA sample. Training adds 20 percentage points to the 55% baseline, giving 75%
before workforce adjustment. Other existing non-zero rates are unchanged.
`fallback_pass_rate` in `default_game_rules.tres` is also 55%; it prevents a fresh
or legacy zero-result QA state from starting at zero. Later quality penalties can
still reduce current output; this rule applies to the starting baseline. The
checklist mechanic in [#164](https://github.com/rstebbens/AgileAventures4/issues/164)
is separate work.

## Inspect a running game

Open the existing state inspector with **F6**, or through the **F5** developer menu.
It shows the baseline, active quality bonus, workforce factor and final acceptance
rate. Each modifier now shows both its current and planned capacity and quality
effects, together with its source, status and timing. Reading this breakdown does
not advance time or mutate a modifier.

## Saved states and verification

Version 5 saves include the authored baseline separately from historical QA.
`StateSnapshot.FIELD_PATHS` explicitly maps each existing flat save key to its
component field. Existing v1–v4 saves migrate to the QA-derived fallback (`-1.0`)
without changing historical totals. Positive legacy rates remain unchanged; a zero
QA result now receives the positive fallback rate. Existing earlier migrations
still run before restoration. The snapshot audit checks every component field, duplicate ownership and missing
save mappings. Rule configuration, computed retention status and diagnostic traces
are not copied into a save.

The clock-write lint gate permits assignments only in production initialisation,
`production_state.gd::complete_qa()` and
`production_state.gd::advance_production_day()`. All chapter actions use the shared
entry point. The regression suite covers saved-state round trips, independent
sessions, daily continuation and modifier timing; the modifier breakdown test also
checks planned, active and expired quality and detached inspection results.
