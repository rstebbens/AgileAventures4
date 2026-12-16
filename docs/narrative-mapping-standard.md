# Narrative mapping standard

## Purpose and authority
Maintain reproducible chapter maps that distinguish agreed narrative (AA4_Narrative spreadsheet), implemented behaviour (GitHub at a pinned commit), and verified behaviour (regression results). Follow AGENTS.md. Never silently resolve discrepancies or change narrative to fit code.

## Procedure
1. Read current AGENTS.md, pin the source commit, and record the spreadsheet revision or retrieval date. Inspect the relevant chapter controllers, dialogue JSON, interaction routing, dialogue lifecycle, game state, production rules, item usage, department access and tests.
2. Enumerate every reachable conversation, choice, continuation, optional interaction, inventory prerequisite, state guard, objective and chapter transition. Include repeat visits, cancellation, recovery, alternate order, unavailable choices and terminal paths. Preserve exact choice labels and stable narrative IDs; reference source file/function or JSON key for every node.
3. Reconcile each item with the spreadsheet. Record missing, conflicting, planned-only and implementation-only items in a discrepancy register. Do not invent missing dialogue or outcomes. Escalate narrative decisions to the owner.
4. Record each decision's preconditions, state writes, exact numeric changes, units, caps, normalisation, delayed effects, duration, repeatability and day advancement. Distinguish immediate production from future capacity, accepted output from gross output, and narrative claims from simulation rules.
5. Record every notebook checkbox: ID, exact label, visibility condition, completion predicate and refresh trigger. Distinguish optional objectives from progression gates.
6. Produce GitHub-renderable Mermaid flowcharts in docs/narrative-maps/ with one overview per chapter and separate subgraphs/files for complex conversations. Link full dialogue references rather than duplicating dialogue text. Provide a decision/effect table and objective table alongside each map. Show cross-chapter dependencies explicitly.
7. Verify every branch against the pinned source and spreadsheet; check Mermaid rendering, missing references, unreachable nodes, unhandled outcomes, circular dependencies and objective completion paths. Cross-check existing regression assertions and identify missing tests. Report static review separately from executed tests and manual validation.
8. Update maps and discrepancy register in the same change as affected narrative or gameplay. Record source commit, spreadsheet retrieval date, review date and validation status. Do not label maps complete until all paths have been reconciled; unresolved items remain visible.

## Visual convention
- Blue rectangle: conversation or dialogue beat.
- Purple diamond: player decision; label outgoing edges with exact choices.
- Green rectangle: notebook objective; include checkbox ID and completion predicate.
- Orange rectangle: day advancement; show exact increment and trigger.
- Red rectangle: business effect; include magnitude, units and timing.
- Grey rectangle: prerequisite/state guard; label conditional edges.
- Dashed edges: optional/repeat paths or planned-only dependencies (explicitly label which).
- Use text labels as well as colour for accessibility. Use stable unique node IDs, short labels, and consistent top-to-bottom flow. Avoid giant diagrams; link detailed submaps.

## Required chapter record
Source commit; narrative spreadsheet revision/retrieval date; scope; overview; detailed branch maps; dialogue source index; decision/effect table; objective table; dependency/transition table; discrepancy register; regression coverage and validation status.

## Quality gate
No claim of completeness without source reconciliation and branch coverage review. No claim of runtime verification without actual execution. Documentation changes do not authorise gameplay changes. Follow repository branch and merge gates.
