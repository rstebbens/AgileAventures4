# Narrative validation V1

Run `godot --headless --path . --script res://tests/narrative_validator.gd`.

The validator checks shipped JSON contracts for Halvefords, Kevin, Suzy and Helen, including nested factory decisions, missing outcomes, duplicate choice labels and required branch data. Negative controls remove a consequence and a warehouse branch in memory. Both regression and deployment workflows run this gate.

AA4_Narrative remains the authoritative design source. This gate validates implementation data only; it does not synchronise the sheet, prove global reachability, verify knowledge or inventory dependencies, or simulate arbitrary chapter paths. Finance deferred references are checked for presence, not completion. Empty warehouse endings are valid because the controller commits immediately. No narrative content is changed.

Future versions should derive an explicit graph from the authoritative narrative relationships and compare it with implementation, including intentional terminal states and deferred content.
