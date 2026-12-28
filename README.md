# Agile Adventures 4

A Godot 4 prototype of Dave's organizational coaching adventure. https://rstebbens.github.io/AgileAventures4/

## Current prototype
- **3D diorama boardroom** with an orthographic isometric camera, modeled furniture, lighting and shadows
- Dave as the controllable character, Martin as an NPC
- Arrow keys/WASD to walk; E near an object to interact
- Mouse/touch to select objects or move toward a point
- Halvefords' 1,200-bicycle Christmas order, research, dialogue and three choices
- Decision locked after selection
- Separate 3D factory reveal for Speed, Comfort or Cost
- Return to boardroom with updated dashboard and Martin dialogue

## Authoring reference

- **[Stage directions and Dave commands](docs/stage-directions.md)** — all camera, animation, expression, eyebrow and duration commands, with ready-to-paste JSON examples.
- [Dialogue lifecycle](docs/dialogue-lifecycle.md) — how the game presents dialogue, questions and stage directions.
- [GDScript readability and lint rule](docs/gdscript-style.md) — class-level declarations and local validation.

### Cinematic dialogue controls

Long prompts unlock choices and Next at 80% of the available vertical scroll range; short prompts require no scrolling. In the Godot Inspector, select **DialoguePresentation → Scroll Unlock Fraction** to adjust the threshold (default 0.80). Response buttons use opaque dark charcoal when available but unselected, purple only for hover/press (with a purple focus outline), 90%-opaque lighter charcoal when locked, and Swipe/Next hints use 85%-opaque purple. All action text remains fully opaque white. Edit the shared `scenes/ui/DialogueTheme.tres` resource to change these styles.

### Eyebrow tweening (Dave and Priya)

Use `@actor_brow.side.pose:duration:tween` in a dialogue JSON line. Both suffixes are optional and measured in seconds; the second controls the transition **into** the pose.

| Command | Behaviour |
| --- | --- |
| `@dave_brow.left.high` | Default transition; persistent pose |
| `@dave_brow.left.high:6` | Default transition, then hold for 6 seconds |
| `@dave_brow.left.high:6:0.8` | Raise over 0.8 seconds, then hold for 6 seconds |
| `@dave_brow.left.high:0:1.5` | Raise over 1.5 seconds; persistent pose |
| `@dave_brow.both.medium:0:0` | Reset both eyebrows instantly |

Supported sides: `left`, `right`, `both`. Supported poses: `high`, `medium` (or `med`), `low`.

Select the character's **StageFace** node in the Godot Inspector to configure **Eyebrow Tween Duration** (default 0.25 s) and **Eyebrow Relax Duration** (default 0.40 s). A timed pose holds after the entry tween, then relaxes to medium using the relaxation setting. New cues cancel previous tweens and timers on the same channel without snapping. Existing mouth and body commands are unchanged.

See the [full stage directions reference](docs/stage-directions.md) for further examples.

## Run locally
Install Godot 4.4.1, import `project.godot`, press F5.

## Web deployment
The Actions workflow exports the Godot web build. In Settings → Pages select GitHub Actions as deployment source.

## Visual fidelity
This is a **procedural 3D blockout**, not the finished high-fidelity diorama. The reference aesthetic requires authored 3D assets, refined materials, character models and animation. The factory reveal is still dialogue-driven, not a cinematic animation. The build has not yet been playtested in the Godot editor.

## Next steps
1. Validate the Godot build and interaction behavior.
2. Replace blockout geometry with detailed low-poly / stylized 3D assets.
3. Model Dave and Martin with expressive rigs and fourth-wall animations.
4. Add camera transitions and an animated factory conveyor sequence.
5. Improve mobile controls, navigation around furniture and replay UX.

### Boardroom delivery monitor (#149)

Inspect **SalesMonitor** from Chapter 1 to open **Chrome Plated**: Boring Stats shows the sales target, current flip-chart strategy, initial outcome and production figures; Pretty Graph shows required trajectory, then actual accepted output and current-rate forecast after completed QA/history. Both tabs share Advance 1 day, Advance 7 days and Leave monitor; time controls unlock in Chapter 3 independently of Martin. Martin points to the monitor and never advances time. Inspecting, switching tabs and leaving do not simulate time. Existing intervention milestones, order completion and the deadline interrupt a batch, report actual elapsed days and restore exploration. The editable `scenes/ui/DeliveryDashboard.tscn` uses the shared dialogue theme and device profile; the chart draws only completed accepted history (including the Chapter 2 QA result), target and a distinct forecast. No alternative production clock is introduced.
