# Chapter 3 — Finance / Helen

[All maps](README.md) · [Chapter 3 overview](chapter-03-overview.md) · [Warehouse](chapter-03-warehouse.md) · [Chapter 4 returns](chapter-04-returns.md)

**Design:** SC013, C3-08, C3-F05–25, R055–R056; SC012/C3-F00–01 commission is implemented after Sales evidence; C3-F02–04 now culminate in the Chapter 4 commission decision. **Implementation:** [finance_conversation.gd](../../chapters/chapter_03/finance_conversation.gd), [finance_conversation.json](../../content/finance_conversation.json), [game_state.gd](../../scenes/game_state.gd). Snapshot and review status in [index](README.md).

**Dialogue lifecycle update (17 December 2026, PR #82):** standalone camera directions now use `@dave_camera` to turn Dave physically without replacing spoken question context. Completed topics and recruitment deferrals return to exploration on acknowledgement; a fresh interaction with Helen opens remaining options. No authored spoken text or business effects changed. See [dialogue lifecycle](../dialogue-lifecycle.md).

## Investigation menu / 0–3 progress


```mermaid
flowchart TD
    FEXIT["FinanceExit; Chapter 3 unlocked"]:::guard --> ENTER["Register Helen, Stapler; report visible only after costs"]:::guard
    ENTER --> HELEN["Talk to Helen; scanner unequipped"]:::talk
    HELEN --> OPENED["discussed.opening?"]:::guard
    OPENED -->|"No"| OPEN["C3-F06: budget opening; training -80%, recruitment freeze"]:::talk
    OPEN --> OI{"Interrupt / let her carry on"}:::choice
    OI --> MARK["Record discussed.opening; no progress yet"]:::guard
    MARK --> MENU{"Initial choices filtered by remaining topics/outcomes"}:::choice
    OPENED -->|"Yes"| MENU
    MENU -->|"How much is the recruitment freeze saving us?"| FREEZE["C3-F07: freeze £12k/month vs overtime £18k; existing separate budgets"]:::talk
    FREEZE --> FI{"Interrupt / let her carry on"}:::choice
    FI --> F1["Count freeze once; open freeze submenu (below)"]:::objective
    MENU -->|"Why have we reduced training expenditure?"| TRAIN["C3-F08: training cut, more output but difficulty selling"]:::talk
    TRAIN --> T1["Acknowledge last line; count training once; no day or capacity change"]:::objective
    MENU -->|"Do we know why manufacturing costs have increased?"| COST["C3-F09: costs/returns; offers report"]:::talk
    COST --> CI{"Interrupt / let her carry on"}:::choice
    CI --> C1["Acknowledge last line; finance_costs_observed = true; reveal report; no day"]:::objective
    MENU -->|"Commission discovered and undiscussed"| COMM["C3-F01: Ask about sales commission; acknowledge; no day or effect"]:::talk
    COMM --> EXPLORE
    T1 --> EXPLORE["Return to exploration"]:::guard
    C1 --> EXPLORE
    EXPLORE -. "Player talks to Helen again" .-> HELEN
    F1 --> SUB{"Freeze submenu — see detailed map"}:::choice
    SUB --> END["Definitive hire, one retention outcome, or contractors: +1 day and close"]:::day
    END -. "Revisit; other eligible options remain" .-> HELEN
    SUB -. "Deferral; no day" .-> EXPLORE
    MENU -->|"Empty filtered list"| NONE["No eligible options: close dialogue"]:::guard
    C1 -. "Optional" .-> REPORT["Returns report can be collected independently; no day"]:::guard
    REPORT --> EQUIP["Return to Boardroom; equip report (no day)"]:::guard
    EQUIP --> GIFT["Give returns report to Martin: C3-F24 dialogue"]:::talk
    GIFT --> C4["Final acknowledgement: transfer report, +1 normal production day"]:::day
    C4 --> OBJ4["Chapter 4 unlocked; Three Chapter 4 objectives"]:::objective
    C4 --> C5["Chapter 4: Suzy returns process and resolution"]:::guard
    ENTER -. "Optional" .-> STAPLER["Optional stapler pickup; no day"]:::talk
    STAPLER -. "Return to exploration" .-> HELEN
    classDef talk fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef choice fill:#ede9fe,stroke:#7c3aed,color:#2e1065
    classDef objective fill:#dcfce7,stroke:#16a34a,color:#14532d
    classDef day fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef effect fill:#fee2e2,stroke:#dc2626,color:#7f1d1d
    classDef guard fill:#f3f4f6,stroke:#6b7280,color:#1f2937
```

**Repeated freeze choice:** if `discussed.has("freeze")`, skip its opening dialogue and go straight to the remaining freeze choices. Freeze is counted at first completion of its opening, not when a hire is committed. Training and cost topics disappear once completed. The initial menu can be opened in any order and filters indices back to original JSON choice labels; no duplicate progress. The commission topic appends only when Priya has disclosed her commission and Helen has not yet completed C3-F01. It contributes no Finance objective progress or business modifier. After Chapter 4 unlock, the policy choice remains available until selected. If every eligible option has been used, `show_question` closes with no further dialogue.

## Freeze submenu: all implemented choices

Helen persona update (#130): five short player-directed interruptions (opening, freeze, recruitment, retention and costs), with two options each: purposeful question or let Helen carry on, rejoin the original decisions. All response routes preserve clues, time and effects. None is a commitment. Recruitment deferral and abandoned conversations remain eligible.


```mermaid
flowchart TD
    MENU{"C3-F12: available_freeze() filters these options"}:::choice
    MENU -->|"Could we use some of the overtime budget to recruit more people?"| REC["C3-F13: move overtime budget; one FTE available"]:::talk
    REC --> RI{"Recruitment interruption: ask headcount / let her carry on"}:::choice
    RI --> RJOIN["Different response; same one-FTE and hiring trade-off information; no effect"]:::talk
    RJOIN --> RD{"Recruitment choice"}:::choice
    RD -->|"Let's find someone with experience."| SK["C3-F14: experienced person; about a month"]:::talk
    RD -->|"Let's get someone in as quickly as possible."| UN["C3-F15: quick recruitment; no training programme"]:::talk
    RD -->|"Leave it with me for now."| DEFER["C3-F16: leave budget unchanged; return to exploration"]:::talk
    SK --> SKE["Recruit skilled, arrival t+30; full 3 bikes/day on arrival"]:::effect
    UN --> UNE["Recruit unskilled, arrival t+10; 14-day ramp"]:::effect
    SKE --> DAY["One shared production day; close dialogue and present result"]:::day
    UNE --> DAY
    MENU -->|"Why are people leaving after we've spent three months training them?"| RET["C3-F17: retention opening; exit questionnaires after resignation"]:::talk
    RET --> TI{"Retention interruption: ask questionnaire response rate / let her carry on"}:::choice
    TI --> TJOIN["Different response; same exit-questionnaire insight; no effect"]:::talk
    TJOIN --> RT{"Choose one retention investigation"}:::choice
    RT -->|"Are we paying people enough?"| PAY["C3-F18: bonus for Sales not factory workers"]:::talk
    RT -->|"Perhaps we should speak to the people who actually work here."| WORK["C3-F19: retention_workers outcome only; deferred C4-09"]:::guard
    RT -->|"How much does it cost us every time someone leaves?"| COST["C3-F20: retention_cost outcome only; deferred C4-10"]:::guard
    PAY --> RETEND["Record single retention outcome; prevent all further retention choices"]:::effect
    WORK --> RETEND
    COST --> RETEND
    RETEND --> DAY
    MENU -->|"Could we reduce the cost of the contractors?"| CONT["C3-F22: Suzy sole contractor; no warehouse cover; keep her"]:::talk
    CONT --> CTEND["Record contractors outcome; no modifier, cost or colour change"]:::effect
    CTEND --> DAY
    DAY --> REVISIT["Later talk to Helen: remaining options only"]:::guard
    REVISIT -. "Freeze opening skipped if already discussed" .-> MENU
    DEFER --> INITIAL["Acknowledge last line; explore; recruitment remains eligible; no day"]:::guard
    INITIAL -. "Talk to Helen again; choose freeze" .-> MENU
    classDef talk fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef choice fill:#ede9fe,stroke:#7c3aed,color:#2e1065
    classDef objective fill:#dcfce7,stroke:#16a34a,color:#14532d
    classDef day fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef effect fill:#fee2e2,stroke:#dc2626,color:#7f1d1d
    classDef guard fill:#f3f4f6,stroke:#6b7280,color:#1f2937
```

## Decision/effect table

The freeze submenu includes recruitment only while `hires.size() < hire_limit` (limit 1 in Chapter 3), retention only until discussed, contractors until completed. `finish(outcome)` rejects duplicate outcome keys; recruitment must also succeed in `state.recruit`. On success, writes `completed_outcomes[outcome]=true`, overwrites `finance_outcome`, sets `discussed.retention=true` for any retention branch; advances one shared day, closes dialogue and presents the already calculated result. No additional cost or strategic changes. These flags live in current game/controller instances (not an external save format).

| ID / exact choice | Eligibility and state | Time | Effect |
|---|---|---|---|
| C3-F07 | How much is the recruitment freeze saving us? | Freeze submenu non-empty; mark discussed.freeze once | 0 | Topic +1 if new, submenu; no modifier |
| C3-F08 | Why have we reduced training expenditure? | Not discussed.training → true | 0 | Topic +1; return to exploration |
| C3-F09 | Do we know why manufacturing costs have increased? | Not finance_costs_observed → true | 0 | Topic +1; reveal report; return to exploration |
| C3-F13 | Could we use some of the overtime budget to recruit more people? | Hire allowance available | 0 | Interruption then recruitment menu; no effect |
| C3-F14 | Let's find someone with experience. | Successful recruit(skilled), one FTE | +1 | arrival t+30; +3/day base capacity when active; full relative quality |
| C3-F15 | Let's get someone in as quickly as possible. | Successful recruit(unskilled), one FTE | +1 | arrival t+10; +0.75/day initially; relative quality 0.75; ramp over 14 days to +3/day and quality 1 |
| C3-F16 | Leave it with me for now. | No hire and no outcome marked; remains eligible | 0 | Return to exploration; no money or capacity change |
| C3-F17 | Why are people leaving after we've spent three months training them? | Retention not discussed | 0 | Retention menu only |
| C3-F18 | Are we paying people enough? | retention_pay; complete pay dialogue, then discussed.retention true | +1 | Normal shared production; no new business modifier |
| C3-F19 | Perhaps we should speak to the people who actually work here. | retention_workers; immediate finish, then discussed.retention true | +1 | Normal production; exact discovery deferred C4-09, no worker conversation now |
| C3-F20 | How much does it cost us every time someone leaves? | retention_cost; immediate finish, then discussed.retention true | +1 | Normal production; exact discussion deferred C4-10, no Martin conversation now |
| C3-F22 | Could we reduce the cost of the contractors? | contractors outcome not completed; finish after dialogue | +1 | Normal production; no cost/quality/productivity/strategy/colour change |


Hiring does not instantly produce extra bikes on the commitment day. If commitment occurs at elapsed day t, current production runs at t before increment. Hire becomes effective starting a later production calculation at the arrival day. For novice age a = elapsed_days − arrival, p = 0 before arrival, else 0.25 + 0.75 × clamp(a/14, 0, 1). Novice relative quality q = 0.75 + 0.25 × clamp(a/14, 0, 1). Workforce capacity = 3 + 3p; weighted quality factor = (3 + 3pq)/(3 + 3p); shared warehouse modifiers then multiply capacity. Skilled p=1, q=1 on arrival.

| Milestone relative to commitment | Skilled capacity (bikes/day) | Novice capacity (bikes/day) | Novice workforce quality factor |
|---|---:|---:|---:|
| t through t+9 | 3 | 3 | 1 |
| t+10 (novice arrives) | 3 | 3.75 | 0.95 |
| t+17 (halfway) | 3 | 4.875 | ≈0.9519 |
| t+24 (novice fully productive) | 3 | 6 | 1 |
| t+30 (skilled arrives) | 6 | 6 | 1 |

Values before other multipliers, fractional carry, and Chapter 2 QA. These are alternative hire choices, not cumulative. For example the novice's individual quality is 0.875 halfway through the ramp; the weighted factor is about 0.952. With Chapter 2 0/3 accepted, even additional capacity still produces zero accepted bikes until an explicit future quality intervention. No recruitment expenditure, bonus, or budget accounting is implemented.

## Returns report and other optional interactions

| Interaction | Prerequisite / exact behaviour | Effect |
|---|---|---|
| Monthly returns report C3-F05 / OBJ007 | Manufacturing cost topic complete; visible unless discovered. Unequipped interaction collects `returns_report` if capacity permits; set `returns_report_discovered=true`, hide/remove object. Full inventory leaves it visible. | Evidence only; no day. |
| Inspect / scan returns report | Inventory cycle or equipped scanner on reachable report: “Martin will be interested in this.” | No time or new effect. |
| Stapler | Finance room; collect `stapler_01` if capacity; hide/remove. Inspect “Pew pew pew.” | Optional inventory; no benefits/time. |
| Monochrome room | `FinanceEditable.tscn` uses `room_colour.gd`; enters greyscale, restores visitor colours on exit. | Report pickup calls `set_restored_groups(1)` (Rob’s colour commit); recruitment still does not restore groups (D08). |
| Commission (SC012, C3-F00–01) | Actual Sales commission discovery unlocks one optional Helen topic; acknowledgement sets finance_commission_discussed. | No day, budget, capacity or objective contribution. Policy decision is available after report handover; see Chapter 4. |
| Report handoff | C3-F24: equip collected report, approach Martin, select Give returns report; acknowledge final spoken line to remove report from inventory/hand and set `returns_report_handed_over`, unlocking Chapter 4 and its unresolved objective. Unequipped report leaves normal conversation intact. | +1 shared production day; no replay or respawn. Returns overhead and resolution now belong to Chapter 4. |

## Notebook objective

| ID | Exact label | Visibility | Completion predicate | Gate? |
|---|---|---|---|---|
| finance | Investigate financial constraints (0/3) / (1/3) / (2/3) / (3/3) | Chapter 3 unlocked | `int(discussed.has("freeze")) + int(discussed.has("training")) + int(game.state.finance_costs_observed) == 3` | No; other eligible outcomes remain accessible |

Refresh on notebook opening via `chapter_03.refresh_objectives` and `finance.investigation_progress`. Opening alone counts zero; freeze counts before a hire, retention or contractor outcome. Report collection does not alter the count.

## Dialogue source index and coverage

- OPEN / FREEZE / TRAIN / COST: JSON `opening/initial/freeze/training/costs`; controller `interact → complete_topic → initial → initial_choice`, `costs_complete → reveal_report`.
- Filtered menus: `available_initial / available_freeze / show_question`; `freeze_choices → freeze_choice`. Exact labels above.
- Recruitment: `recruitment/recruitment_intervention/choices/endings[0..2]`, `recruitment_choices / recruitment_choice → finish` or defer to exploration; `game_state.recruit` and productivity functions.
- Retention: `retention.lines/intervention/choices/pay/deferred`; `retention_choices → retention_choice → finish`. Only pay has authored reply; workers/cost are immediate outcomes. Contractors: `contractors.lines`, `finish("contractors")`.
- Report: `register_report / reveal_report / interact("ReturnsReport")`; props in [FinanceEditable](../../scenes/world/FinanceEditable.tscn); [item_usage.json](../../content/item_usage.json). The Finance topic keys and outcomes are controller-local. The equipped report and registered item action enable [chapter_04.gd](../../chapters/chapter_04/chapter_04.gd); [chapter_04.json](../../content/chapter_04.json) owns dialogue. Discovery prevents respawn. Desk and hand reuse the editable [ReturnsReportPaper.tscn](../../scenes/items/ReturnsReportPaper.tscn) mesh.
- Runtime regression source checks post-recruitment revisit displays choices and no stale production prompt, progress 1/3 to 3/3, no day when refreshing, and departing a paused room. Narrative validator checks recruitment/retention/contractor structure. Standalone recruitment regression tests arrival, ramp, weighted quality and one-hire limit. The [Finance UI regression](../../tests/finance_conversation_regression.gd), called from the chapter regression, exercises both recruitment outcomes, all retention alternatives, contractors, filtered menus, repeated deferrals, report pickup and exhausted conversations through displayed buttons in both modes. The updated regression checks that each completed topic closes and that trailing camera directions never replace the preceding spoken question. Still outstanding: exhaustive permutations, report scanning, recruitment colour trigger, browser/mobile visual checks; see [register](discrepancies.md).
