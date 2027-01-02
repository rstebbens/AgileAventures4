# Room-owned walkable areas

Every playable 3D room owns one direct child instance of [WalkableArea.tscn](../scenes/components/WalkableArea.tscn). Its native disabled BoxShape3D is the source of truth for the room-local horizontal rectangle. The Area3D has monitoring, monitorability and both collision masks disabled: it defines a boundary but cannot block an actor. Gizmos are editor-only.

## Configure a room in Godot

1. Instance `WalkableArea.tscn` as a direct child of the room root (already done in the five editable rooms).
2. Right-click the instance and enable **Editable Children** if needed.
3. Select its `CollisionShape3D`. In the Inspector make the BoxShape3D resource unique if shared, then set **Size X** (width) and **Size Z** (depth). The shallow Y dimension is only for the editor handle. Select the parent Area3D to move the envelope. Keep the box axis-aligned in the room; rotate the whole room rather than the envelope.
4. Use the physical obstacle's own StaticBody3D and CollisionShape3D children to block movement. The factory's four original platforms and test track now have editable box colliders matching their mesh dimensions. Move a mesh and its collision follows.

Current authored room envelopes (Factory widened on 24 December to permit movement past Kevin):

| Room | Local minimum X/Z | Width × depth |
|---|---|---|
| Boardroom | −4.55 / −2.9 | 9.1 × 6 |
| Factory | −5.0 / −3.3 | 10 × 6.8 |
| Finance | −4.5 / −3.5 | 9 × 7 |
| Warehouse | −5.5 / −4.5 | 11 × 9 |
| Sales | −5.5 / −4.5 | 11 × 9 |

## Runtime

`walkable_area.gd` reads the configured box relative to the room, scoped to its direct children. Missing or duplicate components return an empty rectangle; Dave stops and reports the configuration on room entry. No room-name fallback. `player_navigation.gd` builds the existing 0.2-unit AStarGrid2D in room coordinates, converting sample points to world coordinates for physics queries. Dave clamps keyboard and auto movement in the same room-local rectangle, and Suzy uses the same area for patrol and scripted walks. This resolves the prior world/local mismatch under the Boardroom's scaled root. Existing approach markers, item interactions and collision layers remain intact.

Room access, exit registration and narrative availability remain separate from the walkable envelope; a new room may still need that content wiring. The boundary is a rectangle, not a polygon or an automatically baked navigation mesh; preserve the established flat-floor gameplay and use authored colliders for obstacles.

## Regression

[walkable_area_regression.gd](../tests/walkable_area_regression.gd) verifies all five authored bounds, independent physical factory colliders and a physical walking route past Kevin, Suzy's shared envelope, an unnamed translated/rotated room, pathfinding around a real obstacle, resizing, keyboard clamp, click destination clamp and missing/duplicate configuration. Existing physical NPC approach, Dave heading, warehouse and chapter regression tests remain enabled.

## Worker interaction markers

Chapter 4 locates the retention worker's authored `InteractionPoint` marker by its Inspector interaction ID (`RetentionWorker`), recursively within the factory. The marker may be renamed or nested under its character. Set `interaction_target` and `highlight_mesh` relative to the marker in the Inspector; for a marker directly under Andrew, the target is `..`. This single target drives the worker conversation and goggles visibility. The finance and worker-improvements regressions cover registration, marker renaming, target resolution and safety effects.

## Suggestion-driven physical improvements

For a new visual improvement, place an independently editable Node3D in the room (or on a character's bone attachment), set it hidden initially, and attach `scenes/components/suggestion_visibility.gd`. Set **Suggestion Id** to the stable ID in `content/chapter_04.json` and **Approved Decision** to its action ID (normally `approve`). Enable **Disable When Hidden** for a prop with collision or processing. Do not add another state flag or check the objective label. The factory synchronises these props on approval, entry and production-day changes; warehouse braces synchronise on approval and entry. Both workers use the same goggles scene. Recruitment-dependent workbench logic remains with factory recruitment.

The factory coffee machine reuses the coffee station scene and is decorative only; it is not interactable until a separate interaction is designed. Its day-three approval has no production modifier but consumes that day's suggestion slot.


## Ambient NPC activity (#155)

Each eligible room-owned NPC has an editable `AmbientActivity` child using [ambient_actor.gd](../scenes/components/ambient_actor.gd). Its Inspector settings control walk/idle/work clips, walking speed, animation cadence multiplier per unit of movement speed (default: Dave's 2.5 / 1.5), idle pause range, facing node, interaction marker, optional preferred destinations and work anchor. It uses the same physics-aware route planner and room envelope as Dave; no separate navigation mesh or room-specific roaming code is required. Suzy retains her scripted walk and existing patrol markers and speed modifier.

The room coordinator runs only visible, processing-enabled actors in the active room. It budgets one new route per physics tick, pauses ambient activity for scripted phases and while Dave approaches or stands near a character, and keeps registered interaction positions current. Paul participates only after arrival. Ambient movement does not change gameplay state or advance time.

Andrew and Paul prefer their own imported Walk clip when available, falling back to a shared editable walk AnimationLibrary derived from the existing factory worker walk. Kevin's roaming facing uses the negative-Z front; his separate dialogue-facing configuration is unchanged. Martin uses compatible lower-body walk tracks adapted from Dave's existing animation. Their original idle, dialogue and work clips remain available. Work clips run only near visible work anchors and while stationary; tune visual alignment in the editor if needed.

[ambient_activity_regression.gd](../tests/ambient_activity_regression.gd) exercises actual movement and animation on all seven NPCs, room bounds, hidden and recruited actors, work animation, inactive rooms, live interaction targets, scripted suspension and production-day isolation.
