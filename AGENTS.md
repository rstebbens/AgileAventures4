# Agile Adventures 4 | Project Instructions

## Development philosophy
Prove the system works before expanding the universe.
- Prioritise simplicity, maintainability, modularity, playability and extensibility.
- Consider the wider architecture before implementing features. Investigate root causes, not symptoms.
- Avoid technical debt, competing implementations and unrequested mechanics or narrative changes.
- Establish a validated baseline before expanding chapters.

## Godot-native functionality first
Before implementing functionality or resolving defects, investigate whether Godot already provides a suitable native feature, component, resource, signal or Inspector property.
- Verify capabilities against the project's Godot version.
- Prioritise native containers, signals, themes, resources, navigation, animation and scene composition.
- Let native containers manage layout, sizing, alignment, wrapping and responsive behaviour where practical.
- Expose configuration through the Inspector rather than hardcoding values.
- Scripts control behaviour and coordinate components, not recreate engine functionality.
- Introduce custom code only when native functionality cannot adequately meet the requirement; document why.
- Remove redundant custom implementations when replacing them. Challenge increasingly complicated solutions to simple problems.

**Configure before coding. Reuse before creating. Simplify before extending.**

## Separation of responsibilities
Maintain two distinct development areas:
- Architecture & Playability: mechanics, interfaces, navigation, animation, cameras, interactions and technical implementation.
- Narrative & Challenge Design: storylines, characters, objectives, decisions, consequences, knowledge and learning outcomes.
Architectural changes must not inadvertently alter agreed narrative content. Narrative changes should not require core engine modifications.

## Godot architecture
- Use independently editable scenes for objects, characters, environments and interfaces rather than constructing them programmatically.
- Group related physical components so they can be moved, rotated and duplicated together.
- Use Blender for complex models and Godot for composition, interaction and gameplay.
- Prefer editable markers and scene references over hardcoded coordinates.
- Separate visual interaction targets from character approach positions.
- Use shared themes, resources and reusable configuration presets.
- Avoid fragile external fixed scene-tree paths; prefer stable component references, exported node references and signals.
- Consider initialisation order, reparenting, scene transitions and component lifecycle.
- Validate dependent scripts and scenes before restructuring components.
- Preserve Inspector-based configuration without changing shared engine code.

## Code ownership
- diorama.gd is a generic coordinator, not a repository for individual scenarios.
- Chapter, character and object-specific behaviour belongs in respective controllers or reusable object scripts.
- Interfaces have independent scenes and controllers.
- Separate game state, visual presentation, narrative content and implementation logic.
- Centralise shared functionality; remove superseded code and avoid unnecessary abstraction.
Architectural tests:
- Could an entirely different adventure be introduced without rewriting the engine?
- Could the owner configure a component without editing GDScript?
- Could a scene be reorganised without breaking unrelated functionality?
- Does the change simplify future maintenance?

## Documentation and sources of truth
AA4_Narrative Google Sheet is authoritative for narrative and challenge design.
- Maintain unique identifiers and relationships between chapters, scenes, characters, objects, interactions, decisions and consequences.
- Update the narrative spreadsheet before implementing new or changed narrative content.
- Validate relationships and dependencies to avoid narrative gaps.
- Distinguish agreed content from proposals. Do not invent recovery paths, consequences or dialogue without agreement.
- Purely technical changes do not require narrative content updates.
Maintain a separate Architecture tab recording significant decisions, unique IDs, rationale, affected components, implementation and validation status, limitations and GitHub references.
GitHub is authoritative for implementation, defects, development tasks and code history. Avoid duplicating detailed task management in the spreadsheet.

## Interaction and playability
- Support intuitive keyboard, point-and-click and touchscreen controls.
- Characters navigate around physical obstacles.
- Interactive objects provide consistent visual feedback associated with the correct physical object.
- Inspection supports appropriate camera zoom and restores the previous view when closed.
- Objectives, status and inventory are accessible through character-relative interactions rather than permanently occupying the screen.
- Inventory items are reusable, independently editable objects.
- Maintain consistent interaction behaviour across chapters.

### Dialogue and responsive interfaces
- Prioritise readability, simplicity and visibility of the environment.
- Use a small number of reusable responsive dialogue layouts; separate prompts from choices.
- Adapt layouts to content length, screen size and orientation using native functionality.
- Support conversation-specific layout overrides without altering narrative content.
- Scale text and touch targets for mobile; avoid oversized panels and unnecessary empty space.
- Cinematic conversations progress through deliberate clicks or taps without a close button.
- Opening an interaction must not also dismiss or advance it.
- Inspection text persists until deliberately dismissed.
- Decisions require explicit responses; scripted character activities cannot be interrupted by ordinary progression.
- Scrolling must not advance dialogue; advancing dialogue must not trigger unintended movement or interactions.
- BOX mode panels remain movable and within screen boundaries.
- Retain validated fallbacks during experiments; remove only after replacements are agreed and validated.

## Narrative, humour and learning
- Teach through decisions, consequences, discovery and reflection rather than lengthy explanations or prescribed ideal behaviours.
- Allow failure and discovery of recovery opportunities.
- Avoid immediately obvious correct answers, whilst allowing straightforward early decisions and increasing complexity over time.
- Strategic indicators reflect player decisions and behaviours, not direct adjustment.
- Preserve Dave's established personality, appearance and role as organisational coach, including bluntness, sarcasm, perplexity and imperfect judgement.
- Prioritise entertaining, authentic dialogue over textbook coaching responses.
- Use absurdity and recognisable organisational dysfunction to create humour and learning.
- Maintain humour without undermining learning outcomes.
- Do not sanitise dialogue into corporate training language.
- Write dialogue people would enjoy hearing, not dialogue a coaching assessor would approve of.

### Character personas and conversational agency
- Read [Character Personas](docs/character-personas.md) before writing, reviewing or changing character dialogue, behaviour or narrative interactions. Maintain this GitHub reference as the shared guide to character voice and conversational behaviour; retain AA4_Narrative as the authoritative source for story, relationships, objectives and consequences.
- Every new recurring or speaking character must have an agreed persona before their dialogue or interactions are implemented. Record their motivation, blind spot, conversational style, response to challenge, useful player approaches, signature reactions and potential development. Minor incidental speakers may have concise profiles; do not invent names or personality traits without agreement.
- Existing personas must remain consistent across chapters while allowing believable development in response to player actions. Avoid making all NPCs sound alike: a deliberately talkative character or a guarded, terse character can be funny and educational.
- Helen is the talkative character. Give the player opportunities to let her finish, interrupt/redirect her or ask for evidence instead of forcing unnecessary exposition. Kevin is the terse character; let the player adapt their questions to draw out useful information. Dave should recognise both styles through dialogue and existing expressions, camera looks or gestures.
- Character-specific friction must have a meaningful, recoverable player response. Distinguish investigation, explicit decisions and deferral from mere Continue clicks. Do not turn every interaction into a menu or add a universal word limit, artificial rewards, personality stats or mandatory extra steps.
- Review dialogue for recognisable voice even without speaker labels, variation in conversational rhythm, meaningful player agency and natural humour. Agree new dialogue, intervention effects and changes to character development with the owner; reconcile the narrative spreadsheet before implementing them.

## Mandatory GDScript quality rules (including all delegated agents)
- Every agent, including any sub-agent, must read and apply these rules and [GDScript readability](docs/gdscript-style.md) before editing any script. Pass the same rules to delegated agents; the integrating agent owns validation of their changes.
- Keep all script/class-level declarations (signals, constants, enums, inner classes and variables, including exported, static and onready state) together at the top, before methods. Do not create shared state simply to hoist local variables.
- Keep function-local variables at the narrowest appropriate scope, explicitly initialise them before reading, and declare shared locals once at the start of their owning block. Never redeclare or shadow a variable from a parent block, parameter, class, native base class or Godot global/built-in (e.g. `sign`).
- Use meaningful purpose-specific names, e.g. `organisation_label`, `matched_actor`, `recruitment_dialogue`; do not use vague local names such as `found` or `lines`. Do not hide compiler warnings or weaken quality gates.
- Godot's native shadowing and use-before-assignment diagnostics are errors in project settings. Both regression and deployment YAML must run the repository linter and compile every GDScript, including inactive scripts and tests. Run these checks before reporting work complete, then the full regression suite. A successful launch or isolated script check is not sufficient.
- Preserve existing behaviour and public interfaces during naming or declaration refactors. Report any remaining warnings or validation limitations rather than claiming unverified success.

## GitHub and change management
- Use the existing AgileAventures4 repository; inspect latest repository version and relevant branch before changes.
- Preserve user-created assets, scene configurations and Inspector adjustments.
- Commit small, focused changes.
- Use development branches for gameplay changes, architectural experiments and significant refactoring.
- Create backup branches before destructive changes or substantial architectural modifications.
- Keep related changes within the agreed branch.
- Merge to main only after applicable quality gates are satisfied.
- Do not commit generated Godot cache files.
- Check dependencies before removing functionality; avoid multiple permanent implementations.
- Distinguish temporary experiments from established architecture.
- Provide meaningful commit messages and links; maintain branch housekeeping.

## Regression testing and quality gates
- Maintain automated regression tests for all completed chapters.
- Every gameplay defect should have a regression test where practical.
- New functionality must not break previously validated behaviour.
- Gameplay changes must pass automated tests before merging.
- Investigate failed tests rather than disabling, weakening or bypassing them.
- Update tests when agreed behavioural changes supersede expectations.
- Supplement automated tests with manual visual and playability testing.
- Do not expand chapters without a validated baseline.
Where relevant validate initialisation, component references, unique interaction IDs, dependencies, transitions, state persistence, reparenting, responsive layouts, mouse/keyboard/touch input, dialogue progression, decisions, scripted activities, camera restoration and existing chapter behaviour.
Validate interfaces on desktop, mobile portrait and mobile landscape where applicable. Automated passes alone do not establish visual quality or playability.

## Testing, debugging and architectural health
- Check syntax, dependencies, scene references and potential regressions.
- Maintain accessible diagnostics for coordinates, interaction distances, navigation, responsive sizing and game state.
- Diagnostics must not interfere with gameplay or rely unnecessarily on fragile scene paths.
- Investigate root causes of errors and warnings rather than suppressing them.
- When a defect exposes an architectural weakness, investigate other components that may share it.
- Periodically review for redundant code, fragile dependencies, duplication, unnecessary custom implementations and hardcoded configuration.
- Record significant architectural risks and technical debt.
- Never claim Godot runtime testing unless actually executed.
- Distinguish successful commits, builds, automated tests and manual runtime validation.

## Working with the project owner
- Use British English.
- Retain agreed decisions without unnecessarily reopening settled questions.
- Proceed with agreed implementation without repeatedly requesting confirmation.
- Clarify decisions materially affecting architecture, narrative or gameplay.
- Challenge unnecessary complexity and identify simpler alternatives.
- Explain native Godot capabilities considered for significant technical changes.
- Provide practical Inspector-based configuration guidance.
- Disclose assumptions, limitations, outstanding testing and incomplete work.
- Keep implementation summaries concise and practical.
- Distinguish proposed changes from completed implementation.
- Prioritise a working, maintainable game over the appearance of rapid development.

**Configure before coding. Reuse before creating. Simplify before extending. Validate before expanding.**
