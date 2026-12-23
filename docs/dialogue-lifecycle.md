# Dialogue lifecycle — question and response contract

**Architecture decision AA4-UI-QUESTION-01:** one chapter-facing question entry point. Chapter controllers own narrative routing and consequences; `DialogueSession` owns the presentation lifecycle. One native scene (`DialoguePresentation.tscn`) supports both CIN and BOX. The JSON and AA4_Narrative design IDs remain the text/design references. No additional narrative branch or consequence is introduced.

## Where to inspect Chapter 1

| What you want to find | File / search anchor |
| --- | --- |
| Actual dialogue, question, answers, comments following decisions | [content/halvefords.json](../content/halvefords.json) → `dialogue`, `decision`, `factory`, `results` |
| Sequence of Martin's conversation | [chapter_01.gd](../chapters/chapter_01/chapter_01.gd) → `# 1. INTRODUCTION`, `# 2. ABOUT TO ASK`, `# 3. RESPONSE RECEIVED` |
| Complete chapter, choices, effects, flags and dependencies | [Chapter 1 narrative map](narrative-maps/chapter-01-boardroom.md) |
| Decision presentation and validation | [dialogue_session.gd](../controllers/dialogue_session.gd) → `ask`, `ask_from_current_line`, `question_id` |
| Native UI layout / visibility and stale button protection | [dialogue_presentation.gd](../controllers/dialogue_presentation.gd) → `set_choices`, `prompt_has_visible_area`, `fit_dialogue` |
| Inspector-editable UI | [DialoguePresentation.tscn](../scenes/ui/DialoguePresentation.tscn), [CharacterPrompt.tscn](../scenes/ui/CharacterPrompt.tscn), [ResponseChoices.tscn](../scenes/ui/ResponseChoices.tscn) |

Chapter 1's scenario-controlled coffee cycles, locked-factory message and strategy reminder now reside in the JSON alongside the conversations; their wording is unchanged. The default object-owned inspection text and interaction cycles may still be configured in the respective authored Godot scenes, and technical UI labels (Continue, Next, QA, etc.) remain UI/controller concerns. Do not add another copy of authored text to a controller.

## One clear progression

```mermaid
flowchart TD
    A["READ INTRO: halvefords_conversation → SC001"] --> B["ABOUT TO ASK: show_decision → decision.prompt + options"]
    B --> C["PRESENT: DialogueSession.ask(C1_PRODUCTION_PRIORITY)"]
    C --> D["AWAIT RESPONSE: complete prompt and choices; phase = decision"]
    D -->|"Explicit button choice"| E["RESPONSE RECEIVED: decide(value)"]
    E --> F["Record choice and strategy once; commit dialogue"]
    F --> G["Factory cutaway; branch lines; return; first QA"]
```

Why this matters: the previous `show_decision()` wrote the question into `game.message.text`, then called `choices()`. The common choices helper reopened a hidden panel by presenting an empty line, overwriting the question. This is a lifecycle defect, not merely a font sizing issue. The code now installs the complete question before setting response buttons. No chapter should manipulate a message Label or open the panel to prepare a decision.

## Shared API for chapter authors

- `dialogue.start(lines, next_phase, placement, on_final_line, on_line)`: play authored lines. `next_phase` is the chapter's continuation after the final line is deliberately advanced. `on_final_line` is different: it runs as the final line appears and may attach a decision to that line. `on_line` may temporarily lock a scripted character action.
- `dialogue.ask(id, prompt, options, callback, phase, layout)`: explicit new question or context-bearing menu. Requires non-empty ID, prompt, response options and callable. The callback receives the selected label. Default phase `decision` cannot advance by tapping outside a response. Provide the chapter's existing specialised phase where required.
- `dialogue.ask_from_current_line(id, options, callback, phase, layout)`: attach responses to the final *visible* authored line (including history in BOX mode). Never use a hidden/stale line. Revisited finance menus carry a neutral UI topic heading if there is no new spoken line; no new character dialogue is invented.
- `dialogue.show_status(prompt, phase)`: present an inspection or QA result without response buttons.
- `dialogue.clear_choices()` / `dialogue.hide_for_action(phase)`: script-driven activities; no ordinary progression permitted by the relevant phase.
- `dialogue.close()`: invalidates the prior presentation and pending buttons; it does not commit narrative consequences.

`question_id`, `question_prompt`, `question_options` are the current decision's diagnostic contract; they are cleared when the presentation changes or closes. Existing game state and chapter callbacks remain authoritative for business effects. The presentation renderer refuses blank prompts with choices; a generation guard rejects old button callbacks, and deferred scroll work is scoped to the current presentation. Native button signals use a single deferred, bound response handler so a response cannot replace its controls during native input dispatch. Before accepting a response, the handler checks the menu generation, panel visibility and callback validity. A new question or close also discards the previous line sequence and continuation; deferred scrolling checks that the game and panel still exist. Native Label wrapping, ScrollContainer and container layouts remain in use. CIN and BOX share the same question state.

### Cinematic scrolling and response contrast

The shared [DialoguePresentation](../scenes/ui/DialoguePresentation.tscn) exposes **Scroll Unlock Fraction** in the Inspector (default 0.80). For an overflowing prompt in cinematic mode, Continue/Next and response choices unlock once the native vertical scrollbar has covered 80% of its **scrollable range** (`max_value - page - min_value`, rounded down to the nearest logical pixel so fractional sizing cannot demand the final pixel). This is a navigation threshold, not a measurement of how much the player actually read. A prompt with no scrolling required never locks; once an overflowing prompt unlocks, scrolling back or a viewport reflow does not relock that prompt. A new prompt resets the gate. The remaining text is still scrollable, and scrolling never selects a choice or advances dialogue. BOX mode retains its existing unrestricted progression.

The shared [DialogueTheme](../scenes/ui/DialogueTheme.tres) defines opaque neutral charcoal unselected choices, purple hover/pressed/hover-pressed feedback with a purple focus outline, 90%-opaque lighter charcoal disabled choices, and a `DialogueHint` Button theme variation for Swipe/Scroll to read more and Next/Tap to continue with an 85%-opaque purple background. Text is always fully opaque white, including disabled controls. These are Inspector-editable theme styles; the cinematic dialogue lettering, font sizing and scroll layout are unchanged.

[Dialogue scroll regression](../tests/dialogue_scroll_regression.gd) exercises the real portrait scrollbar at 75% and 80%, checks that the bottom is not required, verifies per-prompt reset and no-overflow behaviour, and checks the resolved Button theme colours and opacity. **Regression rule:** unselected choices must remain neutral; purple is reserved for active selection feedback. A native pointer press must only highlight the chosen button, and release must still commit exactly once. Physical mobile portrait/landscape playtesting remains necessary.


### Native layout invariant

Do not treat `visible` or the existence of a button as proof it can be read or clicked. Native wrapped buttons can briefly request a very large minimum height before their container assigns the final width. Godot can automatically grow a Control to that temporary minimum but does not automatically shrink it again. At a 1190×700 logical desktop viewport (1920×1129 display), the first Finance menu reproduced a 3679-pixel panel with its contents at y=-2991; the prompt and all three answers still existed. The shared renderer now coalesces native minimum-size, resize and viewport notifications, measures after the container sort, and reapplies the settled height using anchors/offsets in both modes. Mode switches restore the session's authored placement and bring the current line into view. Do not introduce chapter-specific geometry or callbacks for this defect.

## Stage directions — authoring commands

**Architecture decision AA4-STAGE-01:** a single [stage direction controller](../controllers/stage_directions.gd) interprets explicit JSON commands. The dialogue session decides **when** to execute a cue; the controller resolves **which actor** and **what action**; the actual character/AnimationPlayer performs the action. No new `say()` wrapper, second dialogue renderer or chapter-specific command parser.

### Supported syntax

| JSON entry | Behaviour |
| --- | --- |
| `"@dave_camera"` | Turn Dave towards the active Camera3D. |
| `"@dave_animate.wave"` | Play Dave's actual Wave clip; normal idle poses cannot immediately interrupt it. |
| `"@dave_animate.thinking"` | Play Dave's Thinking once, then return to Idle. |
| `"@dave_animate.thinking:3"` | Repeat Thinking for three seconds, then return to Idle. |
| `"@dave_expression.smile"` | Smile until another mouth cue changes it. |
| `"@dave_expression.sad:2.5"` | Look sad for 2.5 seconds, then return to neutral. |
| `"@dave_expression.neutral"` | Reset the mouth immediately to neutral. |
| `"@dave_brow.left.high"` | Raise the left eyebrow until changed. |
| `"@dave_brow.right.low:2"` | Lower the right eyebrow for two seconds, then return it to medium. |
| `"@dave_brow.both.medium"` | Return both eyebrows to medium (also accepts `med`). Each side accepts `high`, `medium` and `low`. |
| `"@helen_animate.thinking"` | Play Helen's existing Thinking clip. |
| `"@helen_animate.laugh"` | Valid command format; works once Helen has a real Laugh clip. Currently unavailable; a warning is logged and dialogue continues. |
| `"@<actor>_camera"` | Face the camera using the actor's rig override or Godot's native `look_at`. |
| `"@<actor>_animate.<clip>"` | Play the named AnimationPlayer clip, matched case-insensitively by basename. |

Start each direction on its own JSON array entry with `@`. Use lower-case actor IDs and action names, with a dot before the animation name. Spoken words remain normal strings. For example:

```json
[
  "HELEN: But we're comfortably within our headcount budget.",
  "@dave_camera",
  "@dave_animate.wave",
  "DAVE: Right."
]
```

This is an authoring example, not an extra shipped conversation. The cues turn Dave and start his animation, then display his line; neither cue adds a click or appears in the scrolling text. Trailing commands after the last spoken statement run while that statement remains visible, including when showing a question. A terminal line still requires acknowledgement. Consecutive commands run in order (they do not wait for an animation to finish; a later animation on the same actor can supersede an earlier one). Mode switching and redisplay never replay a command. The original eleven Finance/Warehouse camera directions and six Chapter 1 asides are migrated, plus Chapter 1's existing demographic camera reaction.

### Expression timing and the Dave rig

**AA4-STAGE-02:** use an optional `:seconds` suffix (positive seconds, including decimals). Eyebrow commands additionally support `:duration:tween` with a zero duration for persistent pose and zero tween for instantaneous entry. The Inspector defaults are 0.25 s eased entry and 0.40 s relaxation; timed brows hold for the full duration after reaching the target. Mouth, left brow, right brow and body are independent channels. With no duration, a mouth/brow pose persists across dialogue steps, mode switches, conversation endings and room changes until explicitly changed. With a duration, it resets to that channel's default (neutral mouth, medium brow) rather than the previous pose. A newer cue on the same channel cancels its earlier reset; other channels are unaffected. Time runs during dialogue and exploration; the cue does not pause conversation or add a click. Body clips without a duration use their existing natural playback; a timed body clip repeats until the timer expires, then resumes Idle. Walking or scanning interrupts the directed body clip. Example:

```json
[
  "@dave_camera",
  "@dave_animate.thinking:3",
  "@dave_brow.left.high:3",
  "@dave_expression.sad:3",
  "DAVE: Right."
]
```

Dave's updated GLB contains the actual Thinking clip and native blend shapes on Mouth_smile (Smile, Neutral, Sad), Brow_L and Brow_R (SetHigh, SetMed, SetLow). The [facial component](../controllers/character_face.gd) selects one blend shape per mesh (other pose weights zero) so authored poses do not accidentally stack; it owns independent native one-shot Timers. The default neutral/medium selection intentionally replaces the GLB's exported multi-key weights. Select **StageFace** inside Dave.tscn to configure mesh names in the Inspector. The shared controller does not know the mesh paths; Dave delegates facial commands to this component. Other characters can reuse it once their equivalent shape keys are available. Timed body clips currently require Dave's controller; untimed clips remain supported for all registered actors.

### Register another character in Godot

1. Open the character's scene and select its root Node3D (not an interaction marker or mesh).
2. In the Node dock's Groups section, add `stage_actor_<id>`, e.g. `stage_actor_kevin`. Existing registered actors: Dave, Helen, Martin, Kevin and Suzy.
3. The controller locates the registered actor in the current room at the time the cue runs, not a cached actor in another room. Duplicate actor IDs in the same room are rejected.
4. For animation commands, the actor needs an AnimationPlayer with the named clip. Its own controller can optionally implement `play_stage_animation(clip, duration = 0.0)` to cooperate with animation state/movement. Otherwise the central controller uses the native player and queues Idle after a non-looping clip if available.
5. For camera commands, Godot's native forward direction is -Z; set boolean node metadata `stage_front_positive_z` for a +Z-facing character (Kevin uses this), or implement the actor's `face_camera()` hook for a model-specific rig. Dave's existing hook preserves his art/collision separation.

Commands use real assets and do not create animations. Invalid/unknown commands, missing actors and unavailable clips are logged; a command never becomes on-screen text. The pre-import narrative validator checks syntax, known actor group IDs, a real spoken line and illegal commands in choices; clip availability is checked at runtime. The Chapter 1 factory cutaway shares the command executor; Dave's camera cue acts on the existing hidden boardroom Dave during the cutaway (the cutaway does not yet show his model). Existing scripted warehouse walking/search choreography and unrelated emote rules remain unchanged.

`DialogueSession.start()` separates `on_final_line` (attach a question to the visible final spoken line) from `on_complete` (after deliberate acknowledgement and session cleanup). Original JSON indices remain available to chapter-owned character action callbacks. The chapter regression exercises the actual Wave, Thinking and camera actions, including the rotated camera and preserving animation across a mode switch.

## Finance: inspect the conversation loop

[Finance controller](../chapters/chapter_03/finance_conversation.gd) and [authored Finance JSON](../content/finance_conversation.json) are separate.

- **READ** — `say()` is the sole Finance line-start wrapper; its continuation names the next stage. Terminal branches explicitly pass the terminal flag.
- **ABOUT TO ASK** — `show_question()` handles all four Finance question IDs. Callers explicitly specify whether to use the current authored line or a topic heading on a revisit; the routine filters available choices once.
- **RESPONSE RECEIVED** — `_receive_response()` maps the clicked label back to its original authored index using the snapshot from that question. No nested label/index callbacks.
- **COMMIT AND RETURN** — `finish()` protects the one-time outcome, closes dialogue, and uses the existing shared production presentation. The production status closes before a new visit. Training, manufacturing costs and recruitment deferral also return to exploration after the last spoken line, without advancing the day. Talk to Helen again to select another available topic. Opening/freeze/recruitment/retention questions within a pathway remain linked. Empty menus close rather than constructing an orphan decision.

The [Finance UI regression](../tests/finance_conversation_regression.gd) runs real displayed choices in CIN and BOX, including repeat deferrals, both hiring options, all three retention alternatives, contractors, costs/training in different orders, report pickup, exit/re-entry, exhausted menus and two queued presses. The regression also checks actual panel, prompt and button rectangles before the first Finance menu is switched CIN → BOX → CIN at the reported desktop scale; it exercises representative mobile portrait/landscape geometry and uses native pointer hit-testing for ordinary decisions. The regression additionally verifies the last spoken question, absence of stage cues in both display and history, real camera-facing orientation (including a rotated camera in the shared chapter test), and explicit return to exploration after completed topics. Both CI workflows fail on GDScript runtime errors and require the regression completion marker. This does not establish mobile/browser-specific behaviour.

The regression also walks Dave to Helen through the real pointer input path for the last unresolved topic and walks him out of Finance after all conversations. A phase of `explore` alone is not enough to assert playable movement. Navigation queries use Dave's configured collision capsule (including its scale and offset), rather than the former fixed-size proxy. On arrival or a blocked route, Dave resolves the requested interaction once if he is inside its configured activation range.

## Inspect a problem in the game

1. Follow the chapter's ABOUT TO ASK marker and find its JSON key.
2. The diagnostics overlay shows the question ID, phase, whether the prompt matches the requested text, visible area, actual/expected option count, count of responses inside the viewport, and the actual/minimum panel rectangle while a question is active.
3. `Prompt: INVALID` indicates a content/presentation mismatch; `area: INVALID` indicates a visibility/geometry issue. Check mode, viewport and scroll state rather than editing the dialogue wording.
4. If Dave cannot walk, press **F3** for the world diagnostics. The phase, movement gate, notebook/drag/production flags, pending interaction and collision count distinguish dialogue locks from navigation problems.
5. Run the narrative validator and the chapter regression. The latter follows the real Chapter 1 introduction, changes presentation modes and representative viewport sizes, tests pause/resume and selects the actual response button rather than calling the consequence function directly.

Headless geometry assertions do not prove legibility, contrast, browser-specific CSS scaling or finger interaction. Verify manually on desktop, Android portrait and Android landscape before merging. Existing long-text layout presets remain; no separate third renderer or global setting was introduced.
