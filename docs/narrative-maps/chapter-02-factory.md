# Chapter 2 — Factory / strategy and direction

[All maps](README.md) · [Previous: Chapter 1](chapter-01-boardroom.md) · [Next: Chapter 3](chapter-03-overview.md)

**Design:** CH002 / SC006–SC008; C2-01, C2-07–42 (C2-02–04 superseded); REL012–REL015 and REL019. **Implementation:** [chapter_02.gd](../../chapters/chapter_02/chapter_02.gd), [chapter_01.gd](../../chapters/chapter_01/chapter_01.gd) (factory transition), [chapter_02.json](../../content/chapter_02.json). Snapshot and review status in [index](README.md).

## Overview


```mermaid
flowchart TD
    UNLOCK["Chapter 1 recovery_discussed = true"]:::guard
    UNLOCK --> ENTER["Enter FactoryDoor: register Kevin and Scanner"]:::guard
    ENTER --> KEVIN["SC006: talk to Kevin"]:::talk
    KEVIN --> PRIORITY{"Original priority?"}:::choice
    PRIORITY -->|"Speed"| SP["Speed branch below"]:::talk
    PRIORITY -->|"Comfort"| CO["Comfort branch below"]:::talk
    PRIORITY -->|"Cost"| CT["Cost branch below"]:::talk
    SP --> DEC["Terminal response sets chapter_02_decided and QA count; strategy change"]:::effect
    CO --> DEC
    CT --> DEC
    DEC --> OBJ["team checkbox: chapter_02_decided"]:::objective
    DEC --> RETURN["Interact BoardroomDoor"]:::guard
    ENTER -. "Optional before or after decision" .-> SCANNER["Pick up scanner if inventory space; optional, no day"]:::guard
    SCANNER -. "Continue exploring" .-> ENTER
    ENTER -. "Return before terminal decision: no QA; re-enter later" .-> UNLOCK
    RETURN --> DAY["SC007: +1 elapsed day exactly once"]:::day
    DAY --> QA["Test representative bike; +3 gross; add selected 0–3 accepted; reject remainder"]:::effect
    QA --> QOBJ["qa checkbox: chapter_02_complete"]:::objective
    QA -->|"Return to boardroom"| MARTIN["Return to boardroom; SC008 Martin: 400 days versus Christmas"]:::talk
    MARTIN --> DEPT["Finish named chapter_02_end continuation: unlock Finance, Sales, Warehouse"]:::guard
    DEPT --> DOBJ["delivery checkbox: chapter_03_unlocked"]:::objective
    DEPT -. "Repeat Martin; no additional day" .-> MARTIN
    DEPT -. "Optional" .-> REVISIT["Factory revisit: Kevin says Come back later; no production rerun"]:::talk
    classDef talk fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef choice fill:#ede9fe,stroke:#7c3aed,color:#2e1065
    classDef objective fill:#dcfce7,stroke:#16a34a,color:#14532d
    classDef day fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef effect fill:#fee2e2,stroke:#dc2626,color:#7f1d1d
    classDef guard fill:#f3f4f6,stroke:#6b7280,color:#1f2937
```

## Terminal decision paths

Every decision edge reproduces its JSON label. The quoted savings, speed gains and commercial claims in the opening lines are narrative context, not extra modifiers. Nodes reference workshop IDs and JSON keys (zero-based option indices).

### Speed

```mermaid
flowchart TD
    S0["C2-07–09: speed target, removed brakes"]:::talk --> SD{"Kevin asks for direction"}:::choice
    SD -->|"Don't drop quality."| S0["C2-10, C2-30: OK.…"]:::talk
    S0 --> S0E["C2-10, C2-30: 0/3 initial QA; future acceptance 55%; strategy quality +0.02"]:::effect
    SD -->|"What do you think the business will think of bikes with no brakes?"| S1["C2-11–12, C2-31: Well, they're not going to sell many, are they? And I imagine Halvefor…"]:::talk
    S1 --> S1E["C2-11–12, C2-31: 2/3 accepted; clarity discovered"]:::effect
    classDef talk fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef choice fill:#ede9fe,stroke:#7c3aed,color:#2e1065
    classDef objective fill:#dcfce7,stroke:#16a34a,color:#14532d
    classDef day fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef effect fill:#fee2e2,stroke:#dc2626,color:#7f1d1d
    classDef guard fill:#f3f4f6,stroke:#6b7280,color:#1f2937
```

### Comfort

```mermaid
flowchart TD
    Q0["C2-22–23: suspension, no access to requirements"]:::talk --> QD{"Kevin asks for direction"}:::choice
    QD -->|"Did you consider checking with Martin?"| Q0["C2-24, C2-35: No, should I have?…"]:::talk
    Q0 --> Q0E["C2-24, C2-35: 1/3 accepted; autonomy -0.05"]:::effect
    QD -->|"Have you considered checking the requirements?"| Q1["C2-25: Kevin follow-up question"]:::talk
    Q1 --> Q1D{"Respond to follow-up"}:::choice
    Q1D -->|"Yes"| Q10["C2-26, C2-36: Great. Could you send them over? We'll review what we've built against…"]:::talk
    Q10 --> Q10E["C2-26, C2-36: 2/3 accepted"]:::effect
    Q1D -->|"No"| Q11["C2-27, C2-37: Fair enough. I'll find out who has them. It would probably save us a l…"]:::talk
    Q11 --> Q11E["C2-27, C2-37: 3/3 accepted; autonomy +0.05"]:::effect
    classDef talk fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef choice fill:#ede9fe,stroke:#7c3aed,color:#2e1065
    classDef objective fill:#dcfce7,stroke:#16a34a,color:#14532d
    classDef day fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef effect fill:#fee2e2,stroke:#dc2626,color:#7f1d1d
    classDef guard fill:#f3f4f6,stroke:#6b7280,color:#1f2937
```

### Cost

```mermaid
flowchart TD
    C0["C2-15–16: subscription brakes, claimed 15% savings"]:::talk --> CD{"Kevin asks for direction"}:::choice
    CD -->|"Is there a way to reduce costs without dropping quality?"| C0["C2-17: Kevin follow-up question"]:::talk
    C0 --> C0D{"Respond to follow-up"}:::choice
    C0D -->|"Yes"| C00["C2-18, C2-32: Brilliant. I'll tell the team to source cheaper components.…"]:::talk
    C00 --> C00E["C2-18, C2-32: 0/3 initial QA; future acceptance 55%; cost +0.02"]:::effect
    C0D -->|"No"| C01["C2-19, C2-33: Fair enough. We'll stick with what we've got for now.…"]:::talk
    C01 --> C01E["C2-19, C2-33: 0/3 initial QA; future acceptance 55%"]:::effect
    CD -->|"Is margin a target?"| C1["C2-20–21, C2-34: Well, Martin keeps telling us to improve margins, but nobody's actuall…"]:::talk
    C1 --> C1E["C2-20–21, C2-34: 2/3 accepted; clarity discovered"]:::effect
    classDef talk fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef choice fill:#ede9fe,stroke:#7c3aed,color:#2e1065
    classDef objective fill:#dcfce7,stroke:#16a34a,color:#14532d
    classDef day fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef effect fill:#fee2e2,stroke:#dc2626,color:#7f1d1d
    classDef guard fill:#f3f4f6,stroke:#6b7280,color:#1f2937
```

## Decision and effect register

At the terminal continuation `advance()`: set `chapter_02_decided=true`, assign `chapter_02_accepted`, set `clarity_discovered` to branch Boolean (default false). Apply cost/quality deltas to x/y respectively; subtract their sum from speed z (floor at zero), then normalise all three weights by their total. Autonomy is clamped to 0–1. Record one `factory_decision` history entry. The strategy vector is not the QA acceptance rate. No time passes on decision, nor on reopening a conversation before a decision. Actual production occurs on the return door after a decision; its guard blocks repeats during and after the run.

| Priority | Exact decision path | Workbook / JSON path | QA accepted / waste | Cost / quality / speed deltas (fraction before normalisation) | Autonomy change | Clarity |
|---|---|---|---|---|---|---|
| Speed | Don't drop quality. | C2-10, C2-30; `Speed.options[0]` | 0 / 3 | +0.00 / +0.02 / -0.02 | +0.00 | false |
| Speed | What do you think the business will think of bikes with no brakes? | C2-11–12, C2-31; `Speed.options[1]` | 2 / 1 | +0.00 / +0.00 / +0.00 | +0.00 | true |
| Comfort | Did you consider checking with Martin? | C2-24, C2-35; `Comfort.options[0]` | 1 / 2 | +0.00 / +0.00 / +0.00 | -0.05 | false |
| Comfort | Have you considered checking the requirements? → Yes | C2-26, C2-36; `Comfort.options[1].options[0]` | 2 / 1 | +0.00 / +0.00 / +0.00 | +0.00 | false |
| Comfort | Have you considered checking the requirements? → No | C2-27, C2-37; `Comfort.options[1].options[1]` | 3 / 0 | +0.00 / +0.00 / +0.00 | +0.05 | false |
| Cost | Is there a way to reduce costs without dropping quality? → Yes | C2-18, C2-32; `Cost.options[0].options[0]` | 0 / 3 | +0.02 / +0.00 / -0.02 | +0.00 | false |
| Cost | Is there a way to reduce costs without dropping quality? → No | C2-19, C2-33; `Cost.options[0].options[1]` | 0 / 3 | +0.00 / +0.00 / +0.00 | +0.00 | false |
| Cost | Is margin a target? | C2-20–21, C2-34; `Cost.options[1]` | 2 / 1 | +0.00 / +0.00 / +0.00 | +0.00 | true |


After the second run (from a normal Chapter 1 start): total produced = 6; total accepted = branch accepted (0–3); total waste = 6 minus accepted; elapsed_days = 1. Future production uses the explicitly authored baseline when present: Speed / “Don't drop quality” starts at 55%. Both Cost cheaper-components responses also start at 55%; every terminal outcome now explicitly authors a positive baseline. Existing non-zero rates are unchanged. Active quality improvements and workforce adjustments apply afterwards. A representative BikePass test only for 3/3 (otherwise BikeCrash); animation failure does not change the QA total. Production here does not populate Chapter 3 daily history.

## Optional interactions and dependencies

| Interaction | Availability / behaviour | State/time |
|---|---|---|
| Scanner (C2-13, C2-41 / OBJ005) | Registered in factory after recovery, until owned. Collect “Hand scanner” if inventory space; hide model and remove interaction on success. Four persistent inventory-inspection lines cycle. | Shared inventory only; no QA, knowledge flag or time; not a gate. |
| Kevin before decision | Branch opening repeats if conversation abandoned; no commitment until terminal continuation. | No production/time. |
| Kevin after decision (C2-42) | “KEVIN: Come back later, when we have more bikes.” Even before return QA; no choice replay. | None. |
| BoardroomDoor before decision | Restore boardroom immediately; Martin repeats investigation reminder. | No production/time. |
| BoardroomDoor after decision | Run once with `production_running` and `chapter_02_complete` guards. User chooses Return to boardroom, then gets Martin closing. | +1 day, +3 produced; accepted/waste per table. |
| Martin after QA (C2-38) | Repeats 400-day warning; first completed continuation unlocks exits, later repeats harmless. | No time; `chapter_03_unlocked=true` only after warning continuation. |
| Test bike | Click existing animation to replay; does not rerun QA. | None. |

## Notebook objectives

Visible once `recovery_discussed` is true (Chapter 2 unlocked). Refresh on notebook opening.

| ID | Exact label | Completion predicate | Gate? |
|---|---|---|---|
| team | Check with the team about their investigation | `chapter_02_decided` | Required for second QA |
| qa | Review the production results | `chapter_02_complete` | Required for Martin closing / exits |
| delivery | Discuss delivery capacity with Martin | `chapter_03_unlocked` | Required for Chapter 3 |

## Source index and verification

- SP/CO/CT: `chapter_02.json.Speed/Comfort/Cost.lines` and all nested `options[].lines`; `interact → say_pending → advance → choose`. The branch table gives every exact terminal JSON path.
- SCANNER: `register_factory`, `interact("Scanner")`, `SCANNER_DIALOGUE`, `game_state.collect_item`.
- RETURN / QA / MARTIN: `chapter_01._return_from_factory`, `chapter_02.production`, `chapter_02.closing`, `chapter_01.continue_after_dialogue("chapter_02_end")`, `department_navigation.unlock`.
- Objectives: `chapter_02.refresh_objectives`; acceptance propagated by [game_state.gd](../../scenes/game_state.gd).

The terminal QA counts match C2-30–37, including Comfort/No as the only full acceptance path. C2-40 regarded numerical strategy movements as outstanding; the documented deltas are the actual implementation, not newly approved design. Regression checks structure of every terminal branch (`validate_branch`), one real QA controller invocation with seeded acceptance 3, unlock timing, scanner/equip, repeat visits and no repeated QA. It does not play through all eight choices end to end. See [register](discrepancies.md).
