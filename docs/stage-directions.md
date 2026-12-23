# Stage directions — conversation authoring reference

Use these commands in the **dialogue line arrays** in the chapter JSON files, not in question prompts or response labels. Each command is a separate string, immediately before the spoken line it should accompany. A command never appears as spoken text.

- [Chapter 1 — Halvefords](../content/halvefords.json)
- [Finance conversations](../content/finance_conversation.json)
- [How dialogue progression works](dialogue-lifecycle.md)

## Dave: complete command reference

### Face the camera

| Command | Effect |
| --- | --- |
| `@dave_camera` | Turn Dave towards the active camera. Does not change his facial expression or move him. |

Camera commands do not take a duration. They turn the actor when reached, rather than continuously tracking the camera.

### Body animations

| Command | Effect |
| --- | --- |
| `@dave_animate.idle` | Play the looping Idle animation. |
| `@dave_animate.walk` | Play the looping Walk animation (in place; does not navigate). |
| `@dave_animate.wave` | Wave once, then return to Idle. |
| `@dave_animate.point` | Point once, then return to Idle. Does not equip or use the scanner. |
| `@dave_animate.thinking` | Think once, then return to Idle. |
| `@dave_animate.thinking:5` | Repeat Thinking for five seconds, then return to Idle. |

The current DaveRigged GLB also exports variant clip names `Walk.001`, `Walk.002`, `Wave.001` through `Wave.004`. The generic animation command can select an exact imported name (for example, `@dave_animate.wave.001`); prefer the five canonical clip names above because the Blender-generated variants may change. Clip names are matched case-insensitively. A missing or ambiguous clip logs a warning and is skipped.

### Mouth expressions

| Command | Effect |
| --- | --- |
| `@dave_expression.smile` | Select Smile. |
| `@dave_expression.neutral` | Reset the mouth to Neutral. |
| `@dave_expression.sad` | Select Sad. |
| `@dave_expression.sad:3` | Look sad for three seconds, then reset the mouth to Neutral. |

### Independent eyebrow controls

| Position | Dave's left eyebrow | Dave's right eyebrow | Both eyebrows |
| --- | --- | --- | --- |
| High | `@dave_brow.left.high` | `@dave_brow.right.high` | `@dave_brow.both.high` |
| Medium (default) | `@dave_brow.left.medium` | `@dave_brow.right.medium` | `@dave_brow.both.medium` |
| Low | `@dave_brow.left.low` | `@dave_brow.right.low` | `@dave_brow.both.low` |

`med` is an accepted shorthand for `medium`. Each eyebrow has its own timer. `both` is a convenient way to set the two channels together.

Eyebrows use a native eased blend-shape tween. The optional second suffix is `:duration:tween` (seconds). For example `@dave_brow.left.high:6:0.8` raises the brow over 0.8 seconds, holds it for six seconds, then relaxes to medium. Omit the tween suffix for the actor’s StageFace Inspector `eyebrow_tween_duration` (default 0.25 s). The automatic reset uses `eyebrow_relax_duration` (default 0.40 s). `@dave_brow.left.high:0:0.8` is an untimed pose with a custom tween; `:6:0` is an instant entry followed by a timed hold. Mouth and body cues retain their existing syntax and timing. An interrupted tween continues from the current blend weights; a newer cue cancels the earlier timer and tween.

## Duration and reset rules

| Situation | Result |
| --- | --- |
| No duration on an expression or eyebrow | Remains set across lines, mode switches, conversation endings and room changes until explicitly changed. |
| Append `:seconds`, e.g. `:2.5` | Set the pose for that many seconds, then reset **only that channel** (mouth → neutral, eyebrow → medium). |
| New command on the same channel | Cancels its previous reset timer. |
| No duration on a finite body clip | Play once and return to Idle. Idle and Walk loop naturally. |
| Timed body clip | Play/repeat for the specified period, then return to Idle. Walking or scanning takes priority. |

Durations must be positive finite numbers (decimals allowed); omit the suffix for no timer. With an explicit eyebrow tween suffix, zero hold means persistent, and zero tween means instant. A positive eyebrow duration is the full hold after the entry tween finishes. A timed command does **not** wait or pause the conversation, and timers continue during exploration. The default pose is restored, not the previous expression. Camera, body, mouth, left eyebrow and right eyebrow are independent; changing one does not reset another. Consecutive commands execute in order immediately, not sequentially after each duration.

## Copy-and-paste JSON examples

These are illustrative dialogue arrays, not additional game narrative.

### Sad Dave

```json
[
  "HELEN: Unfortunately, the Christmas party has been cancelled.",
  "@dave_camera",
  "@dave_expression.sad:5",
  "@dave_brow.both.low:5",
  "DAVE: Of course it has."
]
```

### Suspicious Dave (different eyebrows, different durations)

```json
[
  "@dave_camera",
  "@dave_brow.left.high:5",
  "@dave_brow.right.low:2",
  "@dave_expression.neutral",
  "DAVE: And who came up with that idea?"
]
```

### Thinking and smiling simultaneously

```json
[
  "@dave_animate.thinking:4",
  "@dave_expression.smile",
  "DAVE: I have an idea.",
  "@dave_expression.neutral",
  "@dave_brow.both.medium",
  "DAVE: Shall we try it?"
]
```

The smile persists until the neutral command on the later spoken line. Thinking has its own four-second timer. To reset the whole face explicitly, use both `@dave_expression.neutral` and `@dave_brow.both.medium`.

## Other characters

| General form | Behaviour |
| --- | --- |
| `@actor_camera` | Turn a registered actor towards the active camera. |
| `@actor_animate.clip` | Play a real AnimationPlayer clip. Example: `@helen_animate.thinking`. |
| `@actor_expression.pose` | Facial expression (currently implemented for Dave only). |
| `@actor_brow.side.pose` | Independent eyebrow command (Dave and Priya support this). |

Replace `actor` with a registered lower-case actor ID: `dave`, `helen`, `martin`, `kevin`, or `suzy`. Facial cues and timed body clips require the actor's controller to support them. Register/configure new characters using [the lifecycle and rig instructions](dialogue-lifecycle.md#register-another-character-in-godot).

## Troubleshooting and maintenance

- Put a command on its own JSON line *entry*, with quotes and a separating comma where required. Use lower-case actor IDs and action names.
- A cue runs on progression to the next spoken line, not when the dialogue is redisplayed or CIN/BOX mode is switched. Trailing cues on the last spoken beat run without an extra click. At least one real spoken line is required.
- The narrative validator rejects invalid syntax and cues inside response choices. Actor/clip availability is checked at runtime. Never type stage directions as spoken narration.
- There is no generic wait, arbitrary animation method invocation, movement-to-position or game-state-setting command in this grammar.
- Update this reference whenever supported commands, timings or imported canonical clips change. The runtime source of truth is [stage_directions.gd](../controllers/stage_directions.gd), [character_face.gd](../controllers/character_face.gd) and [Dave.gd](../scenes/characters/Dave.gd). The corresponding automated tests are [narrative_validator.gd](../tests/narrative_validator.gd) and [chapter_regression.gd](../tests/chapter_regression.gd).
