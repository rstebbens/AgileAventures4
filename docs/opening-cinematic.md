# Opening cinematic

The default main scene is `scenes/intro/GameIntro.tscn` (Project Settings → Application → Run → Main Scene). The boot logo is disabled via the native Boot Splash setting, with a dark-purple background.

The title has **New Adventure** and the existing global dialogue preference. No Continue button until disk persistence exists. The opening starts after the player presses New Adventure (also permits browser audio playback), and its Skip intro button or Escape goes to the original `scenes/diorama.tscn`. F6 from Diorama still bypasses the intro when testing individual scenes.

The eight `IntroShot` resources on GameIntro are editable in the Inspector: stable beat ID (AA4_Narrative → Opening Cinematic), caption, room, target, camera angles, framing, duration and visual action. The first shot also serves as the title backdrop. One disposable room is loaded at a time; consecutive boardroom shots share that presentation-only room, not the playable room. Native Tween and Timer coordinate shots; the existing BikeCrash clip and Dave pose/facing methods provide the gags. Finance uses a CanvasItem greyscale screen shader, so the shared room materials are not modified. All routes use the same scene transition, without constructing or modifying a gameplay state in the intro.

The original, generated instrumental `assets/audio/opening_theme.ogg` is a light plucked melody with bass and brushed percussion, not music from any other game. It starts only after New Adventure and stops at Dave's reveal. Narration is displayed as readable captions rather than a recorded voice. The initial boot screen is a dark colour, not an additional branded image.

Regression checks visit the actual start scene, all eight beats, skip paths at several stages and the original Chapter 1 initial state. The physical desktop, portrait and landscape composition and Web audio still require visual/playability review.
