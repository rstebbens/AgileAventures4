# Chapter 1 — Boardroom / the absence of strategy

[All maps](README.md) · [Next: Chapter 2](chapter-02-factory.md) · [Discrepancies](discrepancies.md)

**Stage direction update (PR #82):** camera asides in the Chapter 1 JSON are authored as explicit `@dave_camera` cues rather than speaker annotations. The central command controller also handles the existing factory cutaway; no spoken wording or effects changed. See [stage direction authoring](../dialogue-lifecycle.md#stage-directions--authoring-commands).

**Design:** Challenges CH001 and early CH002; Scenes SC001–SC005; Decisions DC001–DC003; Consequences CO001–CO003; Relationships REL004–REL012. **Implementation:** [chapter_01.gd](../../chapters/chapter_01/chapter_01.gd), [halvefords.json](../../content/halvefords.json). Snapshot and review status in [index](README.md).

## Narrative and progression

```mermaid
flowchart TD
    START["Initial boardroom: choice empty; factory_seen false; recovery_discussed false"]:::guard
    START -. "Optional exploration" .-> EXP["Research, Order, Coffee, SalesMonitor; no time or flag gate"]:::talk
    EXP -. "Return to exploration" .-> START
    START -. "Try FactoryDoor before first test" .-> LOCK["No reason to visit the factory just yet."]:::talk
    LOCK -. "Repeat" .-> START
    START --> SC001["SC001 / Martin: order 1,200 by Christmas; 27 gears; mismatched research and target customer"]:::talk
    SC001 --> PREP["ABOUT TO ASK: show_decision loads decision.prompt/options"]:::talk
    PREP --> DC{"C1_PRODUCTION_PRIORITY: What are we prioritizing?"}:::choice
    DC -->|"Speed"| SP["DC001: cost 20%, quality 10%, speed 70%; CO001: omit brakes"]:::effect
    DC -->|"Comfort"| COM["DC002: cost 20%, quality 70%, speed 10%; CO002: unnecessary suspension"]:::effect
    DC -->|"Cost"| COST["DC003: cost 70%, quality 10%, speed 20%; CO003: subscription brakes"]:::effect
    SP --> COMMIT["choice stored once; commit dialogue"]:::talk
    COM --> COMMIT
    COST --> COMMIT
    COMMIT --> O1["Opportunity checkbox: choice not empty"]:::objective
    COMMIT --> SC002["SC002: first factory cutaway; BikeCrash, first REJECTED stamp if played; priority-specific lines"]:::talk
    COMMIT -. "Return to Martin if interrupted" .-> REPEAT["committed: already committed to chosen priority"]:::talk
    REPEAT --> SC002
    SC002 -->|"Return to boardroom"| QA["3 produced; 0 accepted; 3 waste; no day increment"]:::effect
    QA --> O2["Production checkbox: factory_seen"]:::objective
    QA --> SC003["SC003: Three bikes, three failures; reveal strategy board, unlock factory door"]:::talk
    SC003 -. "Optional" .-> REVIEW["SC004: strategy board explains priorities and autonomy; read-only"]:::talk
    REVIEW --> O4["Strategy review checkbox: strategy_inspected"]:::objective
    REVIEW --> HELP{"Help choices"}:::choice
    HELP -->|"Continue"| HUB["Boardroom exploration; strategy board can be revisited"]:::guard
    HELP -->|"Don't show this again"| PURE["strategy_help_dismissed; subsequent visits camera only"]:::guard
    PURE -. "Return" .-> HUB
    SC003 --> HUB
    HUB -. "Independent factory visit, then return: no Kevin/scanner until recovery" .-> HUB
    HUB --> SC005["SC005 / Martin: investigate failure before producing more; he agrees"]:::talk
    SC005 --> REC["recovery_discussed true; autonomy +0.20 capped at 1; no day"]:::effect
    REC --> O3["Investigation checkbox: recovery_discussed"]:::objective
    REC --> NEXT["Chapter 2 unlocked; entering factory registers Kevin and scanner"]:::guard
    NEXT -. "Martin before Chapter 2 QA: investigating reminder" .-> NEXT
    classDef talk fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef choice fill:#ede9fe,stroke:#7c3aed,color:#2e1065
    classDef objective fill:#dcfce7,stroke:#16a34a,color:#14532d
    classDef day fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef effect fill:#fee2e2,stroke:#dc2626,color:#7f1d1d
    classDef guard fill:#f3f4f6,stroke:#6b7280,color:#1f2937
```

The priority cannot be reselected. No notebook read, research discovery, or flip-chart inspection is necessary for Martin to agree recovery. If the first test animation is unavailable, the controller still presents branch dialogue and records the same failure on return.

## Decision and effect register

Initial state: strategy vector (cost, quality, speed) = (0.45, 0.10, 0.45); autonomy 0.25; production totals 0. Every choice's result is scripted; claimed savings or delay within dialogue are **not** production-rate modifiers.

| ID / exact label | Prerequisite / write | Business effect and timing |
|---|---|---|
| DC001 `Speed` | `choice == ""` → Speed; vector (0.2, 0.1, 0.7) | No brakes, first test rejects all 3. No day. |
| DC002 `Comfort` | Same guard → Comfort; (0.2, 0.7, 0.1) | Unrequested suspension; all 3 rejected. No day. |
| DC003 `Cost` | Same guard → Cost; (0.7, 0.1, 0.2) | Braking subscription; all 3 rejected. No day. |
| SC002 return | `!factory_seen` → true; unlock door and board | Set produced = 3, waste = 3; accepted stays 0; no elapsed-day change. One time. |
| SC004 `Continue` / `Don't show this again` | First opening sets `strategy_inspected`; latter option sets `strategy_help_dismissed` | UI only; no strategy or day effect. |
| SC005 investigation | Complete named continuation `strategy_recovery`; `!recovery_discussed` → true | Autonomy 0.25 → 0.45 (clamp 0–1); record one-time strategic change; unlock Ch2. No day. |

Strategy history IDs: `priority`, `investigation`. Coffee cycle changes at priority commit, first failure, recovery agreement. Test-bike clicking on independent factory visits replays existing animation only.

## Notebook objectives

All chapter 1 objectives refresh on notebook opening; completion latches in `set_objective`.

| ID | Exact label | Visible when | Completion predicate | Gate? |
|---|---|---|---|---|
| opportunity | Understand the Halvefords opportunity | Always | `choice != ""` | Choice required |
| production | Observe the first production run | Choice committed | `factory_seen` | Yes (door / recovery) |
| investigation | Ask the team to investigate the factory failure | `factory_seen` | `recovery_discussed` | Yes (Chapter 2) |
| strategy_review | Review the strategy board | `factory_seen` | `strategy_inspected` | Optional |

## Dialogue and interaction source index

| ID / node | Exact content source and dispatch |
|---|---|
| SC001, DC001–003 | `halvefords.json/dialogue.SC001`, `decision.prompt/options`; `halvefords_conversation → show_decision → dialogue.ask → decide`; [question lifecycle](../dialogue-lifecycle.md) |
| COMMIT / REPEAT | `dialogue.commit`, `dialogue.committed`; priority substituted in lower case; `committed_conversation` |
| SC002 | `factory.Speed/Comfort/Cost`, `results`; `visit_factory → _start_factory → _factory_beat → factory_failure_completed` |
| SC003 | `dialogue.SC003`; `factory_failure_completed` after return |
| SC004 | `dialogue.SC004`; `interact("Strategy")`, `_strategy_help_options`; subsequent `dialogue.strategy_reminder` or camera inspection |
| SC005 / NEXT | `dialogue.SC005`, `dialogue.investigating`; `investigation → investigation_agreed → investigation_pending` |
| EXP | `details.Research/Order/Coffee`, authored [Research](../../scenes/objects/research_laptop.tscn), [Order](../../scenes/objects/order_laptop.tscn), [Coffee](../../scenes/objects/coffee_station.tscn) props; `inspection_text`. Dashboard opens [Chrome Plated](../../scenes/ui/DeliveryDashboard.tscn) with Boring Stats and Pretty Graph tabs from Chapter 1. The strategy reflects the flip-chart weights; advance actions remain locked until Chapter 3. |
| LOCK / independent return | `dialogue.factory_locked`; `_visit_factory_independently`, `_return_from_factory`, `_restore_boardroom`, `_replay_factory_animation` |

## Regression coverage

[`tests/chapter_regression.gd`](../../tests/chapter_regression.gd): real SC001-to-question transition, prompt/choice visibility, mode/viewport changes, pause/resume, invalid and immutable choice, first failure counts, strategy help dismissal and camera return, recovery idempotence, factory registration. [`narrative_validator.gd`](../../tests/narrative_validator.gd) checks each choice's dialogue/consequence structure. Full animated playthrough of each first-priority branch is not asserted; model values are statically reconciled with DC001–DC003/CO001–CO003. No gameplay change.
