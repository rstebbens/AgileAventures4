# Architecture gates

Run from the repository root with Python 3.10+ and the CI Godot version.

1. Run `python3 -B -m unittest discover -s tools` and `python3 -B tools/lint_gdscript.py`. D001 requires class declarations above methods. D002 limits direct elapsed_days assignments to production_state.gd initialisation, QA and production. Tests may set up fixtures. Debug tools must use the same clock. D003 flags obvious scenario checks in diorama.gd. Composition and chapter delegation belong there.
2. Run `godot --headless --script tests/narrative_validator.gd`. The existing progression audit owns duplicate action IDs, missing facts, negative controls and invariant tests. It checks the registered graph, not arbitrary dynamic references.
3. Import assets as in CI, then run `godot --headless --script tests/playthrough.gd` and `godot --headless --script tests/chapter_regression.gd`. Inspect script errors as well as exit status. The scheduled wide run stays separate. Check affected devices and visual interactions manually.
4. The main deployment workflow repeats lint, validation and scene tests before HTML5 export and Pages publication. A PR pass alone does not verify export.

## Advisory review

Override thresholds with --function-limit 60, --script-limit 500 and --depth-limit 3. R001–003 prompt review of file size, function span and nested conditions. R004 compares four consecutive substantial statements in three or more chapter/controller scripts after masking strings and comments. Inspect matches before extracting a helper.

Initial #110 measurement on 66 scripts took 0.12 s locally. No errors. One oversized chapter regression script, six long test functions, two deeply nested debug branches and no three-controller matches. These are review prompts, not exemptions.

Check manually for UI business calculations, controller-only durable facts, cross-room visual changes, repeated formulas, silent fallbacks and effects without one-time guards. Pattern checks cannot prove correctness or detect every alias, dynamic assignment or indirect dependency.

## Finance colour (#109)

Public group IDs count Inspector entries from one. Keep the original object paths in order. Report collection restores 2 (AnalystDesk/DeskPlant), retention restores 3 (FloorPlant), report transfer restores 4 (EntrancePlant). Finance registration rebuilds the whole set before the visitor enters. Local commitments refresh only the active Finance room. Do not call the active room from another department. Priya’s commission discovery restores 1 (ManagerDesk/DeskPlant) independently of Helen. Retention cost discovery restores 7 (BudgetBoard). Recruitment commitment on either hire route restores 9 (FilingCabinet1) immediately; deferral does not. The group derives from the existing durable hires array, not arrival or a new flag, so snapshots and revisits restore it independently. Restore original materials on exit.

## In-memory snapshots (#111)

Call StateSnapshot.capture on GameState only at a stable exploration boundary after the dialogue, QA batch, production, scripted activities and room transition have finished. The caller owns this safe point. A mid-conversation checkpoint would lose pending responses. This is an internal data boundary without file I/O or a user-facing load operation.

The current v5 snapshot requires every key in FIELDS; FIELD_PATHS maps those flat keys to the component owners described in [Game state](game-state.md). v1–v4 default the new baseline_pass_rate to the legacy fallback without changing historical output. Positive QA-derived rates are retained; zero-result samples use the positive fallback_pass_rate resource setting. All newly authored terminal outcomes require an explicit rate greater than zero. v1/v2 migrate the one-time production-review introduction to false; v1 also retains its existing Chapter 4 migration. Fresh defaults come from GameState.new(). Keys and the authored inventory, outcome and modifier IDs are stable. Use var_to_bytes and bytes_to_var with objects disabled to retain integers, fractional carries, typed histories and Vector3. Decode returns a new state or an error and never mutates the old session. Attach a successful result before setting up controllers and signals. Register rooms again and refresh objectives to derive topic availability and colours. Do not swap an active scene's state in place.

Exclude trace, presentation, nodes, callbacks and computed properties. The snapshot schema remains unpublished. Reject unsupported versions, missing current keys or unknown fields. Before publishing a new schema add an explicit migration with defaults and fixture tests. Register new durable fields in FIELDS, describe nested types in ROWS, add consistency checks and exercise the next action and daily continuation in snapshot_regression.gd. Explicitly exempt derived properties in its field audit.

## Recurring production review (#91, #92, #98, #93)

Kevin reads the shared effective acceptance and outstanding intervention state. The monitor uses GameState.delivery_forecast (remaining accepted order, current good/day, rounded-up days, deadline). The monitor's authored target initialises GameState.production.order_target; the unpublished snapshot schema includes it. The original Chapter 2 warning remains the department unlock conversation. Martin gives a short read-only pointer. Chrome Plated uses native tabs accessible from Chapter 1; controls unlock at Chapter 3 without a briefing prerequisite. Boring Stats reads the same cost/quality/speed weights as the flip chart (ties keep the original priority when tied, otherwise Cost/Quality/Speed order). The shared metrics formatter keeps the in-world screen and stats consistent. Pretty Graph shows the target immediately, and accepted history and forecast only after completed QA/history. No separate clock.

The explicit monitor advance uses the existing daily simulation for each day. An event on the completed boundary stops the batch. Animation is one native tween/clip at twice normal speed using per-play speed; no global time scale or simulation callbacks. Report handover continues to take precedence through item dispatch. The showroom uses a visual cap of one sale based on history until independent retail design lands. Review text is authored JSON; no new rewards or durable conversation flags; the existing briefing acknowledgement is retained for snapshot compatibility only.
