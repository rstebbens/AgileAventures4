# Chapter 3 — Beyond the factory

[All maps](README.md) · [Warehouse](chapter-03-warehouse.md) · [Finance](chapter-03-finance.md) · [Sales](chapter-03-sales.md) · [Previous: Chapter 2](chapter-02-factory.md) · [Next: Chapter 4](chapter-04-returns.md)

**Design:** CH003 / SC009–SC013, C3-01–09, C3-X01–04, R033–R056. **Implementation:** [chapter_03.gd](../../chapters/chapter_03/chapter_03.gd), [department_navigation.gd](../../controllers/department_navigation.gd), [game_state.gd](../../scenes/game_state.gd), [daily_production.gd](../../controllers/daily_production.gd). Snapshot and review status in [index](README.md).

## Hub and independently eligible conversations


```mermaid
flowchart TD
    ENTRY["SC008 completed; chapter_03_unlocked = true"]:::guard --> HUB["SC009: boardroom hub; three exits appear"]:::guard
    HUB --> MONITOR["Chrome Plated: Boring Stats / Pretty Graph"]:::talk
    HUB -. "Martin without report" .-> POINTER["The figures are on the monitor. Have a look."]:::talk
    POINTER --> HUB
    MONITOR --> ADVANCE{"Advance 1 day / 7 days / Leave"}:::choice
    ADVANCE -->|"Leave"| HUB
    ADVANCE -->|"1 / 7; stop at earliest milestone"| PRESENT
    HUB --> WAREHOUSE["WarehouseExit: enter Warehouse, register Suzy, props, WaitTimeBoard"]:::guard
    WAREHOUSE --> SUZY["SC010: initial conversation or eligible reconsideration"]:::talk
    SUZY --> WOBJ["warehouse checkbox: warehouse_commitment not empty"]:::objective
    SUZY --> WDAY["Definitive A/B/C commit: +1 day"]:::day
    WAREHOUSE -. "Optional" .-> WOBS["Optional computer, checklist, screwdriver, scan; no day"]:::talk
    HUB --> FINANCE["FinanceExit: enter Finance, register Helen and props"]:::guard
    FINANCE --> HELEN["SC013: budget topics; remaining eligible choices"]:::talk
    HELEN --> F["finance checkbox: freeze, training, costs each count once"]:::objective
    HELEN --> FDAY["Definitive hire, retention outcome or contractors: +1 day"]:::day
    HELEN --> REPORT["Manufacturing-cost observation unlocks returns report; no day"]:::guard
    REPORT --> PICKUP["Collect report; no day"]:::guard
    PICKUP --> EQUIP["Equip returns report in notebook"]:::talk
    EQUIP --> MARTIN["C3-F24: Give returns report to Martin"]:::talk
    MARTIN --> MDAY["Acknowledge final line: transfer report, remember handover, +1 day"]:::day
    MDAY --> OBJ4["Chapter 4 unlocked: Three Chapter 4 objectives"]:::objective
    MDAY --> PRESENT
    MARTIN -. "Chapter 5: deferred" .-> FUTURE["Returns administration and warehouse burden"]:::guard
    FINANCE -. "Optional" .-> STAPLER["Optional stapler pickup / report pickup; no day"]:::talk
    HUB --> SALES["SalesExit: showroom / Priya"]:::talk
    SALES --> SOBJ["sales checkbox: requirements discovered"]:::objective
    SOBJ --> SCHOICE{"A.1 / A.2 / C: one intervention"}:::choice
    SCHOICE -->|"A.1 / A.2"| SCAP["Capacity ×1.05 / ×1.10; no day"]:::effect
    SCHOICE -->|"C"| SDAY["+1 day at previous capacity; thereafter ×1.15"]:::day
    SDAY --> PRESENT
    SALES -->|"B: commission discovered"| SC012["Helen: one commission conversation; no day/effect"]:::talk
    PRESENT --> SOLD["Showroom: one display bike sold per shared day, capped at stock"]:::effect
    HUB -. "Optional" .-> FACTORY["FactoryDoor: Kevin training or experience, independent of Helen"]:::talk
    WDAY --> PRESENT["Shared daily-production presentation, then return to same room"]:::effect
    FDAY --> PRESENT
    PRESENT --> EXPLORE["Explore department / BoardroomExit returns to hub"]:::guard
    WOBS --> EXPLORE
    STAPLER --> EXPLORE
    SALES --> EXPLORE
    FACTORY -->|"BoardroomDoor"| HUB
    EXPLORE -->|"BoardroomExit"| HUB
    classDef talk fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef choice fill:#ede9fe,stroke:#7c3aed,color:#2e1065
    classDef objective fill:#dcfce7,stroke:#16a34a,color:#14532d
    classDef day fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef effect fill:#fee2e2,stroke:#dc2626,color:#7f1d1d
    classDef guard fill:#f3f4f6,stroke:#6b7280,color:#1f2937
```

There is no requirement to finish Warehouse before Finance, or vice versa. Each department is instantiated on first visit and reused. The active interaction dictionary is scoped to the room; returning restores boardroom interactions and position. The Chapter 4 opening is the completed report handover; there is no separate Chapter 3 completion gate. Chapter 3 interactions remain available. Sales requirements and independent commission discovery are implemented; the latter unlocks Helen’s extra informational topic. Martin's Chapter 3 production review points to the monitor without advancing time. The monitor is available from Chapter 1 with Boring Stats (including live flip-chart strategy) and Pretty Graph tabs; 1/7-day advancement unlocks in Chapter 3 without Martin's briefing; after collecting and equipping the monthly returns report, Martin offers Give returns report (one-time C3-F24). If unequipped, the regular Martin topic remains available. The report is transferred, Chapter 4 unlocks and one day advances on final acknowledgement; subsequent visits restore the regular information-only monitor pointer. Chapter 5 returns effects remain deferred.

## Shared day and production rules


```mermaid
flowchart TD
    ACTION["Successful warehouse commit/replacement OR completed finance outcome OR Martin report handover OR Sales C OR explicit monitor advance"]:::guard --> SET["Write effects / hire / outcome before simulation"]:::effect
    SET --> TIME["Use starting elapsed_days t; choose active modifiers and arrivals"]:::guard
    TIME --> CAP["Capacity = sum effective FTE × active multipliers"]:::effect
    CAP --> GROSS["Carry fractional gross capacity; floor to produced"]:::effect
    GROSS --> ACCEPT["Carry fractional accepted output; Authored baseline + active quality bonuses, capped; then workforce quality factor"]:::effect
    ACCEPT --> RECORD["Update produced, accepted, waste, last_production and observed history"]:::effect
    RECORD --> ADV["elapsed_days = t + 1"]:::day
    ADV --> SOLD["Refresh showroom from shared history; one illustrative sale only"]:::effect
    SOLD --> VIS["Factory test presentation: pass if rejected == 0; otherwise crash, then same room"]:::talk
    VIS --> PROMPT["Check back in the boardroom for an update on progress."]:::talk
    PROMPT --> HUB2["Explore again; next action may mature a modifier"]:::guard
    HUB2 -. "Another eligible commitment" .-> ACTION
    classDef talk fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef choice fill:#ede9fe,stroke:#7c3aed,color:#2e1065
    classDef objective fill:#dcfce7,stroke:#16a34a,color:#14532d
    classDef day fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef effect fill:#fee2e2,stroke:#dc2626,color:#7f1d1d
    classDef guard fill:#f3f4f6,stroke:#6b7280,color:#1f2937
```

### Numeric model

Source: `game_state.gd::recruit, hire_productivity, workforce_capacity, workforce_quality_factor, daily_capacity, advance_production_day, warehouse_busy, warehouse_wait_minutes, days_remaining`.

- Baseline existing workforce capacity is 3.0 bikes/day (not a count of factory characters). Fully productive extra hire adds 3.0. Before arrival, contributes 0; skilled arrives after 30 days, novice after 10. Novice productivity ramps from 0.25 to 1.0 over 14 days (linear, capped) and relative quality from 0.75 to 1.0; weighted by effective output including baseline 3. See [Finance](chapter-03-finance.md).
- (M) is the product of active independent multipliers with inclusive start and exclusive end, or an indefinite end of -1. Warehouse disruption and sustained throughput do not overlap; replacing a warehouse decision replaces modifiers rather than stacking them. See [Warehouse](chapter-03-warehouse.md). Sales A.1/A.2/C add one independent multiplier ×1.05/×1.10/×1.15; C starts after its committed day.
- At start of day (t), (C = workforce_capacity × M), add C to `production_carry`; gross = floor(carry + 0.000001), subtract gross from carry. Acceptance = min(gross, floor(previous acceptance carry + gross × clamped (authored baseline or QA-derived fallback + active quality bonuses) × workforce quality factor + 0.000001)); subtract accepted from acceptance carry. Waste = gross − accepted. C/3 is displayed productivity (not gross output or delivery). No money model or separate return flow implemented.
- History appends only completed shared-production days with day = t+1, produced, accepted, baseline 3. First two chapter runs use separate logic. Warehouse graph shows produced versus 3/day baseline. Boardroom monitor shows the cumulative accepted history, required delivery trajectory and a shared current-rate forecast.
- Day counter shows `elapsed_days+1`; `days_remaining = max(0, 113 − elapsed_days)`. Narrative deadline 23 December per R043; monitor footer confirms. After Martin introduces the monitor, it offers one day or up to seven, stopping at the first significant intervention, target or deadline. Viewing or leaving the monitor consumes zero days. No automatic simulation while waiting or inspecting. Existing one-time chapter events retain priority.
- `daily_production.present` happens **after** state commit; it does not re-advance time. If test animation is unavailable it warns and returns to exploration. It shows the generic boardroom reminder, not a separate numerical result dialogue.

## Objective and dependency register

Visibility and refresh: `chapter_03.refresh_objectives` executes only after chapter_03_unlocked; notebook refresh on opening. Completion is latched. Objective counters are not chapter/interaction gates.

| ID | Exact label | Completion predicate | Dependencies / status |
|---|---|---|---|
| warehouse | Investigate warehouse efficiency and agree an action | `!warehouse_commitment.is_empty()` | Definitive commitment, not elapsed implementation/disruption; alternatives still eligible per guard |
| sales | Investigate customer requirements with Sales & Marketing | `sales_requirements_discovered` | First Priya opening reaches topic question; no intervention required |
| finance | Investigate financial constraints (N/3) | `finance.investigation_progress() == 3` | N = freeze discussed + training discussed + finance_costs_observed; no hire/report needed; no day for count itself |

| Interaction / choice | Day effect / cross-room prerequisite |
|---|---|
| Navigate Warehouse/Finance/Sales, return, inspect or scan | None; only chapter_03_unlocked required for department exits |
| Warehouse initial/replacement commitment | Exactly +1; changes shared capacity/autonomy and layout, not base acceptance rate |
| Finance recruitment | Exactly +1 on commitment; delayed additional capacity / novice quality effect; one hire limit |
| Finance retention/contractors terminal outcomes | Exactly +1; no productivity/cost/strategy change |
| Finance freeze, training, costs, recruitment deferral | No day / no business modifier until specific terminal outcome; completed training, costs and deferral close to exploration |
| Returns report | Collect after costs observed and with inventory space; no day. Equip report and give it to Martin once; +1 normal production day on acknowledgement; item consumed and unequipped; Chapter 4 unlocked and its returns objective remains pending. Chapter 5 penalty deferred. |
| Sales requirements and commission B / Helen commission | No day or capacity change; B enables Helen and restores the manager desk plant |
| Sales A.1/A.2 | ×1.05/×1.10 capacity and +10 percentage points base acceptance immediately; no day; mutually exclusive with each other and C |
| Sales C | Exactly +1 shared day at prior capacity and quality, then ×1.15 and +10 percentage points |
| Showroom sale | One existing display bicycle after the first shared day; remaining stock preserved; no change to Halvefords totals. Retail demand Chapter 5/6 deferred |
| Factory training | Confirmation counts as day one. Training ×0.75 for three days, then ×1.10 and +20 percentage points. Experience ×1 for seven days, then ×1.05 and +5 points. Add to Priya before capping and applying workforce quality. Revisits report progress and quality recovery clues. |

## Source index

- Hub/exits: `department_navigation.unlock / register_exits / interact / ensure_room`, [authored boardroom scene](../../scenes/world/BoardroomEditable.tscn), [Sales scene](../../scenes/world/SalesEditable.tscn), `chapter_03.register_room`.
- Warehouse and Finance: [detail maps](README.md) link every authored choice and controller.
- Shared day: `game_state.advance_production_day`, `daily_production.present`, [sales monitor](../../scenes/objects/sales_monitor.gd), [day HUD](../../controllers/delivery_countdown.gd).
- Objectives: `chapter_03.refresh_objectives`, `finance.investigation_progress`.

## Regression coverage

[`chapter_regression.gd`](../../tests/chapter_regression.gd) checks exit unlock/cache/room isolation, paused exits, Finance progress 1/3–3/3, Warehouse day/quality and modifier outcomes, scope of objective completion and notebook tabs. [`recruitment_regression.gd`](../../tests/recruitment_regression.gd) exercises capacity and ramp (not invoked in the inspected CI workflow); separate execution recorded in [validation register](discrepancies.md). The Finance UI regression now also covers the report pickup, notebook equipment and held paper, contextual Martin prompt, interrupted handoff, one-time completion, normal production cycle, fallback dialogue and no report respawn. Chapter 3 completion and Chapter 5 remain unimplemented.
