# Chapter 3 — Sales / Priya

[All maps](README.md) · [Chapter 3 overview](chapter-03-overview.md) · [Finance](chapter-03-finance.md)

**Design:** C3-S01–06, C3-S13, C3-X02/X03, C3-F01. Agreed 18 December 2026; future retail demand deferred to Chapter 5 or 6. **Implementation:** [sales_conversation.gd](../../chapters/chapter_03/sales_conversation.gd), [sales_conversation.json](../../content/sales_conversation.json), [sales_showroom.gd](../../chapters/chapter_03/sales_showroom.gd), [game_state.gd](../../scenes/game_state.gd).

## Conversation and consequences

```mermaid
flowchart TD
    ENTER["SalesExit: register Priya & authored display bicycles"]:::guard --> TALK["Talk to Priya"]:::talk
    TALK --> FIRST{"Requirements discovered?"}:::guard
    FIRST -->|"No"| OPEN["C3-S01/02: 120% target; prior priority-specific defect; actual commuter-bike requirements"]:::talk
    OPEN --> OBJ["sales_requirements_discovered = true; Sales objective ticked"]:::objective
    OBJ --> TOPICS{"Remaining eligible topics?"}:::choice
    FIRST -->|"Yes"| TOPICS
    TOPICS -->|"A: if no intervention"| A{"Who takes the requirements?"}:::choice
    A -->|"A.1: Dave"| A1["Final acknowledgement: capacity ×1.05, no day"]:::effect
    A -->|"A.2: Priya"| A2["Final acknowledgement: capacity ×1.10, no day"]:::effect
    TOPICS -->|"C: if no intervention"| C["Agree direct Sales–factory collaboration"]:::talk
    C --> DAY["Final acknowledgement: +1 normal production day at previous capacity"]:::day
    DAY --> C15["Capacity ×1.15 from next day; one display bicycle sold if stock remains"]:::effect
    TOPICS -->|"B: if no commission knowledge"| B["Commission paid on signed contract"]:::talk
    B --> KNOW["Final acknowledgement: commission discovered; no day/production change"]:::guard
    KNOW --> HELEN["Helen: Ask about sales commission once; no day/business effect"]:::talk
    A1 --> EXPLORE["Explore; intervention locked"]:::guard
    A2 --> EXPLORE
    C15 --> EXPLORE
    KNOW --> EXPLORE
    TOPICS -->|"Both resolved"| DONE["Outcome-specific revisit; no reward"]:::talk
    EXPLORE -. "Revisit" .-> TALK
    classDef talk fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef choice fill:#ede9fe,stroke:#7c3aed,color:#2e1065
    classDef objective fill:#dcfce7,stroke:#16a34a,color:#14532d
    classDef day fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef effect fill:#fee2e2,stroke:#dc2626,color:#7f1d1d
    classDef guard fill:#f3f4f6,stroke:#6b7280,color:#1f2937
```

| Route | Eligibility / effect | Narrative learning |
|---|---|---|
| A.1 | A submenu; permanent Sales multiplier 1.05 immediately; zero days | Dave takes requirements and becomes another dependency. |
| A.2 | A submenu; permanent Sales multiplier 1.10 immediately; zero days | Priya owns the requirements handoff. |
| B | Commission undiscovered; knowledge on completion; no day, no capacity effect | Commission is earned at signature rather than acceptance. Enables C3-F01 as an optional extra topic with Helen, once. |
| C | No intervention; exactly one shared day before multiplier 1.15 starts | Ongoing direct collaboration rather than a single handoff. |

A.1/A.2/C use a single `sales_commitment` and a single `sales_throughput` modifier, so they cannot stack or replay. Sales modifiers multiply with existing workforce and warehouse effects. Each commitment adds 10 percentage points of base acceptance when its throughput starts. C runs one day at the previous rate first. No autonomy change. B restores Finance group 1 (ManagerDesk/DeskPlant) on entry. Percentages are not shown in the choices. B can be discovered before or after any intervention; Helen's existing budget options and Finance 0/3–3/3 progress are unchanged. A paused classic conversation can be left and retried before commitment. Requirements discovery is independent from intervention completion and ticks the Sales objective as the first topic menu appears.

## Showroom stock and future demand

Each shared production day increments history exactly once. `production_day_advanced` refreshes the cached Sales room; first entry after earlier days uses the same history count. The editable `display_bikes` list sells one illustrative model after the first day, preserving stands and lighting. The remaining five models stay visible. Priya acknowledges later sales. No showroom sale changes Halvefords produced/accepted/waste, delivery target, quality or the capacity calculation. No sale occurs merely because of visits or information-only dialogue.

**Chapter 5 or 6 (deferred):** showroom/retail demand alongside Halvefords, stock replenishment and allocation of manufactured bicycles. No economic or demand mechanics introduced in V1. Chapter 4 now implements the Finance commission decision; scanning Priya and collectible requirements art remain deferred.

Regression: [Priya stage and interaction](../../tests/priya_stage_regression.gd), [Sales routes](../../tests/sales_conversation_regression.gd), [narrative validator](../../tests/narrative_validator.gd). Full visual/touch playtest remains outstanding.
