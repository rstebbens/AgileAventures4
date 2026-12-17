# Chapter 3 — Warehouse / Suzy

[All maps](README.md) · [Chapter 3 overview](chapter-03-overview.md) · [Finance](chapter-03-finance.md)

**Dialogue lifecycle update (17 December 2026, PR #82):** standalone camera cues use `@dave_camera` as physical actions; choices retain the preceding spoken line. Spoken terminal endings and reconsideration acceptance wait for acknowledgement before committing the unchanged warehouse effects.
**Design:** SC010, C3-W00–18, R039–R054, Item Usage IU006–010. **Implementation:** [warehouse_conversation.gd](../../chapters/chapter_03/warehouse_conversation.gd), [warehouse_conversation.json](../../content/warehouse_conversation.json), [game_state.gd](../../scenes/game_state.gd), [warehouse_layout.gd](../../chapters/chapter_03/warehouse_layout.gd), [production_chart.gd](../../chapters/chapter_03/production_chart.gd). Snapshot and review status in [index](README.md).

## Entry and initial discussion


```mermaid
flowchart TD
    ENTER["WarehouseExit; Chapter 3 unlocked"]:::guard --> VISIT["Talk to Suzy; scanner unequipped"]:::guard
    VISIT --> STATE["Any warehouse_commitment?"]:::guard
    STATE -->|"No"| OPEN["C3-W01–02: part-number order; Dave asks for brake pads; Suzy searches"]:::talk
    OPEN --> MENU{"C3-W03: initial choices, see detailed map"}:::choice
    MENU --> BRANCH["A/B/C discussion; can redirect as often as needed"]:::talk
    BRANCH --> COMMIT["Select same branch again: definitive commitment"]:::guard
    COMMIT --> EFFECT["Set arrangement, apply disruption / throughput / autonomy"]:::effect
    EFFECT --> DAY["Exactly one production day"]:::day
    DAY --> OBJ["warehouse checkbox: commitment not empty"]:::objective
    DAY --> RETURN["Factory presentation then return to Warehouse"]:::talk
    RETURN -. "Revisit" .-> VISIT
    STATE -->|"Yes"| RECONS["Committed: busy, refused, settled, or eligible reconsideration (below)"]:::guard
    ENTER -. "Optional" .-> OBS["Independent computer, collectibles, inventory and scanner clues"]:::talk
    OBS -. "Return to exploration" .-> VISIT
    classDef talk fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef choice fill:#ede9fe,stroke:#7c3aed,color:#2e1065
    classDef objective fill:#dcfce7,stroke:#16a34a,color:#14532d
    classDef day fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef effect fill:#fee2e2,stroke:#dc2626,color:#7f1d1d
    classDef guard fill:#f3f4f6,stroke:#6b7280,color:#1f2937
```

### All initial choices and redirects (exact labels)

Selecting an alternative merely changes `discussion`; selecting the current discussion key again commits it. No time or modifier applied on redirect. A has closing lines; B and C commit immediately. In the following map, the three discussion diamonds are the actual three-option menus. Cycles are intentional and may be traversed in any order.


```mermaid
flowchart TD
    INIT{"C3-W03: first menu"}:::choice
    INIT -->|"Wouldn't it be easier to organise everything alphabetically?"| A{"C3-W04 alphabetical: brake cables B or C?"}:::choice
    INIT -->|"Have you ever watched the guys in the factory build a bike?"| B{"C3-W05 assembly flow: understand factory requests"}:::choice
    INIT -->|"Couldn't we just give everyone a list of the part numbers?"| C{"C3-W06 parts list: laminate outdated spreadsheet"}:::choice
    A -->|"Cables, probably."| AE["A ending: Cables it is; then commit A"]:::effect
    A -->|"Actually, have you ever watched the guys in the factory build a bike?"| B
    A -->|"Would it be easier just to give everyone a list of part numbers?"| C
    B -->|"I still think alphabetical order would be easier."| A
    B -->|"Sounds like a conversation worth having."| BE["Commit B: collaborate with factory"]:::effect
    B -->|"Or we could just give everyone a list of the part numbers."| C
    C -->|"Perhaps alphabetical order would be easier after all."| A
    C -->|"Wouldn't it be worth speaking to the people assembling the bikes?"| B
    C -->|"Just update the spreadsheet and get some copies printed."| CE["Commit C: update and distribute list"]:::effect
    classDef talk fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef choice fill:#ede9fe,stroke:#7c3aed,color:#2e1065
    classDef objective fill:#dcfce7,stroke:#16a34a,color:#14532d
    classDef day fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef effect fill:#fee2e2,stroke:#dc2626,color:#7f1d1d
    classDef guard fill:#f3f4f6,stroke:#6b7280,color:#1f2937
```

## Revisit and reconsideration


```mermaid
flowchart TD
    VIS["Suzy interaction after commitment"]:::guard
    VIS --> BUSY["warehouse_busy?"]:::guard
    BUSY -->|"Yes"| BUSYLINE["I'm busy right now, come back later."]:::talk
    BUSY -->|"No"| COUNT["warehouse_commitment_count >= 2?"]:::guard
    COUNT -->|"Yes"| REFUSE["C3-W18: reorganised twice; leave it alone"]:::talk
    COUNT -->|"No"| CLOSED["warehouse_reconsideration_closed?"]:::guard
    CLOSED -->|"Yes"| SETTLED["Let's give it a chance to work, Dave."]:::talk
    CLOSED -->|"No"| REVISIT["C3-W16: branch-specific opening A/B/C"]:::talk
    REVISIT --> MENU{"Keep or either of two unselected arrangements"}:::choice
    MENU -->|"Keep the current arrangement."| KEEP["Close reconsideration; not a commitment; no day"]:::effect
    MENU -->|"Alternative A/B/C (see exact menu below)"| OBJECTION["C3-W17: You're joking? Already reorganised once."]:::talk
    OBJECTION --> CONFIRM{"Confirm change?"}:::choice
    CONFIRM -->|"Fair enough. Let's leave it as it is."| KEEP
    CONFIRM -->|"I appreciate that, but I think we need to try something different."| ACCEPT["Fine. Perhaps help move everything this time."]:::talk
    ACCEPT --> REPLACE["Replace arrangement and modifier; count becomes 2"]:::effect
    REPLACE --> DAY["+1 day, present production"]:::day
    DAY -. "Repeat after commitment" .-> VIS
    classDef talk fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef choice fill:#ede9fe,stroke:#7c3aed,color:#2e1065
    classDef objective fill:#dcfce7,stroke:#16a34a,color:#14532d
    classDef day fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef effect fill:#fee2e2,stroke:#dc2626,color:#7f1d1d
    classDef guard fill:#f3f4f6,stroke:#6b7280,color:#1f2937
```

Reconsideration choices (C3-W16): **Keep the current arrangement.** and any two of:

| Alternative | Exact label (omitted when already committed) |
|---|---|
| A | Organise everything alphabetically. |
| B | Organise around the factory assembly sequence. |
| C | Give everyone a parts list. |


Branch-specific openings (`reconsideration.opening.A/B/C`) describe results; `objection` precedes confirmation; `acceptance` precedes the second commit. Keep at either menu sets `warehouse_reconsideration_closed=true`. A third commitment is blocked; during disruption the busy response takes precedence over refusal.

## Decision/effect table

All changes are in shared game state at start day t. `commit_warehouse` rejects no Chapter 3 unlock, same key, busy state, closed reconsideration, invalid key, or count ≥2. First and second commitment each advance **one** day (first affected day counts toward disruption). Prior warehouse autonomy contribution is removed before applying new one; the total is clamped to 0–1. Existing history and production carries persist. No warehouse branch changes Chapter 2 QA acceptance. Other independent modifiers and hire effects continue.

| Branch / exact commit label | Disruption t to t+d exclusive | Sustained multiplier from t+d | Wait time (min) | Effective gross capacity without hire / other modifier | Autonomy delta |
|---|---|---|---|---|---|
| A / Cables, probably. | 2 days ×0.75 | ×1.1 | 30 until active → 20 | 2.25 during disruption → 3.3 bikes/day | +0.00 |
| B / Sounds like a conversation worth having. | 3 days ×0.75 | ×1.25 | 30 until active → 10 | 2.25 during disruption → 3.75 bikes/day | +0.10 |
| C / Just update the spreadsheet and get some copies printed. | 0 days ×1 | ×1.05 | 30 until active → 25 | 3 during disruption → 3.15 bikes/day | +0.00 |


Worked example at full QA, no hire, zero carry: A first four days gross 11 bikes; B 10; C 12 (verified assertions in regression). A/B first committed day gross 2, not 3; C first day gross 3. Delays only mature as shared production days advance. A/B layout rearranges ten racks to authored markers and labels A–J / 1–10 after disruption; C uses original layout. Suzy's walking multiplier tracks active warehouse improvement, rest override A 3–5s, B 4–6s, C 2–4s (base 1–3s defaults, Inspector configurable). Busy/revisit/keep/refusal and all redirected discussions have 0 day and 0 new effect. Strategic change history uses `warehouse`, then `warehouse_reconsideration`.

## Optional discovery and scripted actions

| Interaction / design ID | Actual guard and response | Consequence |
|---|---|---|
| Search C3-W01–02 | `opening_action` on index 5 (Stop3), 8 (home), 11 (Stop4/home); current nine lines only reach 5 and 8. During scripted walk `character_action` blocks dismiss/advance; timeout 3600 frames per destination with warning. | No state/time; see discrepancy D05 for unreachable cue. |
| WarehouseComputer (OBJ008; C3-W08/W11) | Unequipped: read-only completed daily-production graph; close restores explore. Equipped scanner: cycles Stock_Master_FINAL_v17.xlsx and seventeen FINAL versions. | No state/time. Actual chart plots gross vs 3/day, not wait-time history or part directory. |
| WaitTimeBoard (C3-W11) | Label read from `warehouse_wait_minutes` at room refresh, no separate interaction required. | 30 before improvement; 20/10/25 after A/B/C respectively; no extra modifier. |
| Checklist (R050/R051) | Without scanner: collect `checklist` (“Bike assembly checklist”) if capacity permits; hide/remove on success. Scanner: identifies checklist before pickup. | Optional inventory; no factory effect. Full inventory shows “Inventory is full.” |
| ScrewDriver (OBJ006; C3-W15) | Collect `screwdriver` (“Left-handed screwdriver”), hide/remove on success; four authored lines shared between inventory and scanner inspection. | Optional; no functional gameplay effect, no day. |
| Suzy (C3-W12; R049) | Scanner if owned/equipped: before decision, A/B during disruption, after active A/B/C, after second commitment (office every other Tuesday; busy takes precedence). | Repeatable information/humour only, no commitment or progress. |
| Dusty stock (C3-W10/W13) | Deferred, no active route. | None. |

## Objectives and dialogue source index

| ID | Exact label | Visibility | Completion predicate | Gate? |
|---|---|---|---|---|
| warehouse | Investigate warehouse efficiency and agree an action | Chapter 3 unlocked; Chapter 3 tab | `!warehouse_commitment.is_empty()` | Not a gate to Finance/Sales, nor requires implementation delay to expire |

Refresh on notebook opening via `chapter_03.refresh_objectives`.

- Opening/initial: `warehouse_conversation.json.opening/initial_choices`, `interact("Suzy") → opening_action → show_choices`.
- A/B/C: `branches.{A,B,C}.lines/choices/ending/effect`, `choose → commit`. Exact choice edges above; empty endings B/C commit without extra line.
- Revisit: `interact("Suzy")` checks busy, count, reconsideration closed; `reconsideration.opening/choices/objection/acceptance`, `reconsideration_choices → reconsideration_selected → confirm_reorganisation → confirm_selected → commit_reorganisation` or `keep_arrangement`.
- Collectibles and props: `register / interact`, [WarehouseEditable](../../scenes/world/WarehouseEditable.tscn), [item_usage.json](../../content/item_usage.json), [item_usage.gd](../../controllers/item_usage.gd), [Suzy rig](../../Models/suzy_rigged.gd).
- Effects: `game_state.commit_warehouse / warehouse_busy / warehouse_wait_minutes / warehouse_improvement`; `warehouse_layout.refresh`, `chapter_03.refresh_interactions`.

## Regression coverage

[`chapter_regression.gd`](../../tests/chapter_regression.gd) asserts scripted search cannot be interrupted, redirect no effect, B commit and busy response, A/B/C modifiers, wait board, scanner lines, four-day totals, all six first→second combinations and refusal of a third, layout and collection. Keep/confirm/alternative menu flows and the unreachable action cue need explicit coverage; tests of the state method are not end-to-end narrative tests. See [register](discrepancies.md).
