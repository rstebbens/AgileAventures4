# Headless routes (#106)

Run from an imported checkout. Use the Godot version from the regression workflow for identical random sequences.

    godot --headless --script tests/playthrough.gd
    godot --headless --script tests/playthrough.gd -- wide
    godot --headless --script tests/playthrough.gd -- random 17
    godot --headless --script tests/playthrough.gd -- optimiser 106 broken

The last command intentionally fails. Removing the report dialogue leaves only unequip available. Re-equipping cannot restore the missing handover. The suite compares two complete traces of that fixture. To reproduce a failure, check out the revision from the JSON, then run its replay command. Single runs write JSON even on success. Compare reachable actions with the last valid route and per-step changes. Counters are produced, accepted, waste and initial QA accepted.

Push and PR runs exercise all named policies plus seeds 0–2. Monday runs use seeds 0–199. Coverage counts action executions including fixtures. The summary reports runner milliseconds excluding Godot startup. Jobs retain traces and the log for failures and scheduled runs for 14 days.

The adapter skips room traversal, rendering and dialogue pacing. It uses real callbacks, topic filters, objective writers, item dispatch, commits and production. Keep the physical scene tests. Only the rapid policy injects production ticks to stress timed effects. Never count those ticks as player recovery. A repeated unchanged choice is a policy loop, not proof of deadlock. A blocked result applies to the modelled actions and needs investigation in the scene.

All nine Kevin leaves are distributed across profiles. Completion is measured across compatible runs. The current boundary is the open Chapter 4 losses objective after exhausting the supported departments. No intentional loss ending exists yet. Connect the classifier to the authored ending when one lands. Add new decisions to the adapter and a policy, then update the boundary and coverage checks together.
