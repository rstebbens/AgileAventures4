# Chapter 4 — Resolve systemic problems

[All maps](README.md) · [Chapter 3 Finance](chapter-03-finance.md) · [Chapter 3 Sales](chapter-03-sales.md)

**Design:** C4-R01–03, C4-C01, C4-H01, C4-X06; issues #100, #121–124, #154. **Implementation:** [Chapter 4 controller](../../chapters/chapter_04/chapter_04.gd), [dialogue](../../content/chapter_04.json), [state](../../scenes/game_state.gd).

```mermaid
flowchart TD
    REPORT["Collect Finance returns report; equip it"] --> MARTIN["Martin: complete report handover"]
    MARTIN --> DAY["+1 shared production day; unlock Chapter 4"]
    DAY --> COMM["Priya: commission discovery → Helen: commission discussion"]
    DAY --> SAFETY["Kevin: reporting policy"]
    DAY --> SUZY["Suzy: learn returns process; −25% capacity"]
    COMM --> POLICY{"Helen: choose commission policy"}
    POLICY --> O1["Orders +0%; delivery +5%; shared +10%"]
    SAFETY --> BOX["Suggestion box: dated handwritten notes"]
    BOX --> O2["Goggles implemented: ×1.15; tick safety; no day"]
    SUZY --> KEVIN["Consult Kevin on direct defect feedback"]
    KEVIN --> CHOICE{"Return to Suzy: agree simplified process?"}
    CHOICE -->|Not now| CHOICE
    CHOICE -->|Agree and acknowledge| O3["Remove only returns overhead; no day"]
    O1 --> COMPLETE{"All three objectives complete?"}
    O2 --> COMPLETE
    O3 --> COMPLETE
    COMPLETE -->|Yes| DONE["Chapter 4 — Complete; exploration continues"]
    COMPLETE -->|No| REMAIN["Outstanding topics remain available"]
```

| Objective ID | Notebook label | Completion predicate |
|---|---|---|
| commission_incentives | Resolve sales commission incentives | Commission policy selected (including retaining order-based incentives) |
| health_safety | Improve health and safety | Reporting policy selected and goggles implemented |
| returns_losses | Resolve the returns losses | Suzy → Kevin → Suzy, confirmed simplified process |

All three appear on report handover; they are independent. Knowledge discovered in Chapter 3 remains valid. Commission policy does not consume a day and capacity effects multiply the existing capacity, rather than modifying quality or order totals. Reporting choice alone is not a safety outcome: seven historical incidents are revealed on simplified reporting, with no time penalty. Other worker suggestions remain optional after the safety objective. More notes arrive on production-day milestones relative to reporting; Paul’s tools only appear after recruitment arrival. Implement at most one change per production day, with no implicit time advance; inspect any note while locked. Each modifier applies from the next production batch and never changes earlier batches. Misleading individual targets increase capacity 10% but reduce QA acceptance 15 percentage points; batch collection reduces capacity 10%. Kevin has a red-and-white bandage attached to his imported `RightHandSocket` once Chapter 4 opens, so Dave can visibly notice the injury. This is presentation only; no reporting, time or capacity effect.

Returns escalation is deliberately reversible: the separate `returns_overhead` multiplier starts when Suzy's opening conversation completes, irrespective of warehouse layout. Consultation and deferral preserve it. Confirmation removes only that modifier; warehouse, commission and other improvements remain intact. No return-processing bikes are added to delivery totals and no automatic production day is triggered. Warehouse discussions remain available; Kevin's safety topic can be chosen while returns consultation is outstanding.

Chapter 4 is complete when all three predicates hold, without unlocking Chapter 5 or blocking earlier topics. Handover and each terminal commitment are one-time. Snapshots v4 preserve suggestion IDs, release day, completed decisions and daily lock; older sequential snapshots migrate prospectively without changing production history. Older snapshots reconcile prior commission decisions on Chapter 4 entry. See [Chapter 4 regression](../../tests/chapter_four_outcomes_regression.gd) for all six objective orders and real dialogue deferral/confirmation.
