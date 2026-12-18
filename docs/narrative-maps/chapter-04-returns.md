# Chapter 4 — Returns (opening)

[All maps](README.md) · [Chapter 3 Finance](chapter-03-finance.md)

**Design:** C3-F24, C4-R01. **Implementation:** [chapter_04.gd](../../chapters/chapter_04/chapter_04.gd), [chapter_04.json](../../content/chapter_04.json), [game_state.gd](../../scenes/game_state.gd). Added 18 December 2026; extends the Chapter 3 maps without changing the agreed spoken dialogue.

```mermaid
flowchart TD
    REPORT["Chapter 3: Finance costs investigated; collect monthly returns report"]:::guard
    REPORT --> EQUIP["Equip report in Dave's notebook"]:::guard
    EQUIP --> MARTIN["In Boardroom: Give returns report to Martin (C3-F24)"]:::talk
    MARTIN --> ACK{"Final acknowledgement?"}:::choice
    ACK -->|"Interrupted / exit"| EQUIP
    ACK -->|"Yes"| TRANSFER["Transfer report; returns_report_handed_over = true"]:::effect
    TRANSFER --> UNLOCK["Chapter 4 unlocked; previous chapters remain accessible"]:::guard
    UNLOCK --> OBJ["○ Resolve the returns losses (0/1)"]:::objective
    TRANSFER --> DAY["Exactly +1 shared production day; no new capacity or quality effect"]:::day
    OBJ -. "Pending" .-> FUTURE["Other Chapter 4 interactions and objective completion not implemented"]:::guard
    classDef talk fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef choice fill:#ede9fe,stroke:#7c3aed,color:#2e1065
    classDef objective fill:#dcfce7,stroke:#16a34a,color:#14532d
    classDef day fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef effect fill:#fee2e2,stroke:#dc2626,color:#7f1d1d
    classDef guard fill:#f3f4f6,stroke:#6b7280,color:#1f2937
```

| ID | Objective | Visibility | Completion |
|---|---|---|---|
| returns_losses | Resolve the returns losses | Completed report handover | Pending future Chapter 4 interaction; no completion on handover |

Collection, inspection, equipping and starting or interrupting dialogue do not advance time or unlock Chapter 4. On successful completion, the shared state derives the unlocked chapter from `returns_report_handed_over` and the controller refreshes objectives. The notebook reuses its native scrollable chapter tabs. Report transfer remains one-time; normal Martin dialogue resumes after it. The single shared production presenter is owned by the runtime, not either chapter. No other Chapter 4 storyline or Chapter 5 returns processing is implemented here.
