# Agile Adventures 4 — narrative maps

**Source snapshot:** [`11c07c9136bbf4aed2c52598d19dd32d2850aa9a`](https://github.com/rstebbens/AgileAventures4/tree/11c07c9136bbf4aed2c52598d19dd32d2850aa9a) (main, PR #78).
**Design source:** [AA4_Narrative](https://docs.google.com/spreadsheets/d/1KtxlZNjDf0CaP0McUfQW_ftK6QIjnBMe8IMi3LTbP9U/edit), read 17 December 2026; last modified 16 December 2026 20:01:42 UTC.
**Reviewed:** 17 December 2026. Static source reconciliation; not a manual playthrough. See [discrepancies and verification](discrepancies.md).

These are maps of implemented paths in Chapters 1–4 (Chapter 4 outcomes updated 20 December 2026; earlier maps retain their original source snapshot), not new narrative. The workbook remains authoritative for agreed design; the pinned code shows what actually executes. The scene and workshop IDs below are workbook references; code keys and predicates identify the implementation. Links to code are relative to the repository for navigation; use the pinned snapshot above if code subsequently changes.

| Map | Scope |
|---|---|
| [Chapter 1 — Boardroom](chapter-01-boardroom.md) | Martin's priority decision, failed production, strategy board, recovery |
| [Chapter 2 — Factory](chapter-02-factory.md) | All eight terminal Kevin outcomes, scanner, QA, capacity warning |
| [Chapter 3 — Beyond the factory](chapter-03-overview.md) | Shared hub, parallel access, objective predicates, daily simulation |
| [Chapter 3 — Warehouse](chapter-03-warehouse.md) | Every initial/redirect/commit/reconsideration option, effects and optional discovery |
| [Chapter 3 — Sales](chapter-03-sales.md) | Priya, customer requirements, three exclusive capacity choices, commission, visual showroom sales |
| [Chapter 3 — Finance](chapter-03-finance.md) | Every currently eligible budget branch, 0/3–3/3, one hire, retention, contractors, returns evidence |
| [Chapter 4 — Returns](chapter-04-returns.md) | Report handover; commission, safety and returns outcomes; completion |
| [Discrepancy and validation register](discrepancies.md) | Design versus implementation, deferred paths, known gaps and test coverage |

## Across chapters

```mermaid
flowchart TD
    C1["Chapter 1 / SC001: Martin presents the order"]:::talk --> D1{"Choose Speed, Comfort or Cost"}:::choice
    D1 --> FAIL["SC002: 3 produced, 0 accepted, 3 waste; no day advance"]:::effect
    FAIL --> INV["SC005: agree investigation"]:::talk
    FAIL -. "Optional" .-> STRAT["SC004: review strategy board"]:::objective
    INV --> UNLOCK2["recovery_discussed = true; Chapter 2 tab unlocked"]:::guard
    UNLOCK2 --> C2["SC006: Kevin's branch follows original priority"]:::talk
    C2 --> QA["SC007: return from factory; +1 day"]:::day
    QA --> RATE["0–3 of 3 accepted; future rate is authored separately or QA-derived"]:::effect
    RATE --> MARTIN["SC008: Martin's 400-day warning"]:::talk
    MARTIN --> UNLOCK3["Complete warning: chapter_03_unlocked = true"]:::guard
    UNLOCK3 --> HUB["SC009: Boardroom remains hub"]:::guard
    HUB <--> W["SC010: Warehouse / Suzy"]:::talk
    HUB <--> F["SC013: Finance / Helen"]:::talk
    HUB <--> S["SC011: Sales room / Priya"]:::guard
    HUB <--> K["Factory revisit: Kevin reminder; no QA rerun"]:::talk
    W --> DAY["Committed actions: +1 production day"]:::day
    F --> DAY
    DAY --> HUB
    F --> REPORT["Optional: collect Monthly returns report"]:::guard
    REPORT --> EQUIP["Equip report, approach Martin: Give returns report"]:::guard
    EQUIP --> C4["C3-F24: acknowledge dialogue; transfer report and +1 normal production day"]:::day
    C4 --> OBJ4["Chapter 4 unlocked: three independent objectives"]:::objective
    C4 --> HUB
    C4 -. "Deferred" .-> C5["Chapter 5: warehouse returns burden; no numerical penalty agreed"]:::guard
    S --> SR["Discover requirements; A.1/A.2/C one capacity intervention"]:::choice
    SR -->|"C only"| DAY
    S -->|"Commission B discovered"| FC["SC012: Helen commission discussion; no day"]:::talk
    DAY --> SOLD["Sell one showroom bike if stock remains"]:::effect
    SOLD -. "Chapter 5 or 6: deferred" .-> RETAIL["Retail demand alongside Halvefords"]:::guard
    classDef talk fill:#dbeafe,stroke:#2563eb,color:#172554
    classDef choice fill:#ede9fe,stroke:#7c3aed,color:#2e1065
    classDef objective fill:#dcfce7,stroke:#16a34a,color:#14532d
    classDef day fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef effect fill:#fee2e2,stroke:#dc2626,color:#7f1d1d
    classDef guard fill:#f3f4f6,stroke:#6b7280,color:#1f2937
```

Solid arrows are implemented progression/dependencies; dashed arrows are optional, repeat or design-only as labelled. Blue = dialogue, purple diamond = choice, green = notebook objective, orange = day, red = business effect, grey = prerequisite/state. Room arrows describe navigation, not mandatory visit order.

## Shared interaction and notebook rules

- [`interaction_controller.gd::interact`](../../controllers/interaction_controller.gd) handles a paused conversation first (resume unless a registered department exit explicitly closes it), then department exits, registered equipped-item actions, scanner/item inspection, authored inspection cameras, Chapter 3 interaction, Chapter 1/2 routing. While scanner is equipped, non-door ordinary interactions may be intercepted even without a scanner rule (result: “No useful result.”); unequip to talk/collect normally.
- [`dialogue_session.gd`](../../controllers/dialogue_session.gd) treats cinematic taps as reveal/continue, not implicit choices; classic dismiss pauses dialogue/choice phases when allowed. Explicit department exit clears pause. Factory tests, daily production, and scripted character actions cannot be dismissed; Chapter 2 choices are locked. Last-line callbacks run as the final line is presented (`finish_line`), whereas named continuations run after advancing past the final line. The maps use “complete” for the corresponding callback/continuation, not a promise of a separate final click.
- [`diorama.gd::_toggle_notebook`](../../scenes/diorama.gd) refreshes all four chapter objective sets immediately before opening in explore mode. [`player_notebook.gd`](../../scenes/ui/player_notebook.gd) shows the unlocked chapter by default and permits earlier unlocked tabs; [`game_state.gd::set_objective`](../../scenes/game_state.gd) latches completed status. No checkbox is directly editable; unlocking uses state predicates, not checkbox totals.
- Inventory is shared, capacity six; duplicate/full collection fails without removing the object. Inspecting items cycles authored lines where provided; equipping/toggling does not advance days. The report handover requires the equipped report and consumes it only on final acknowledgement; scanner results remain informational (see [item rules](../../content/item_usage.json)).
- This documentation follows the [mapping standard](../narrative-mapping-standard.md). Update affected diagrams and discrepancy register alongside narrative/gameplay changes; do not silently fill gaps.

