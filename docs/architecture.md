# Architecture: how the code is laid out

Idan, Dec 31: arrange the structure, folders and files as if Apple wrote the
game themselves - reusable parts, reusable code. This page is the target and
the rules. The move there is incremental: small verified steps, no big bang,
no behaviour change in a pure-move commit.

## The tree

```
ios/JerusalemCat/
  App/            the app shell: entry point, stage, screens' wiring, machine differences
  Core/           plain Swift, no Apple frameworks: maths, easing, shared constants
  Gameplay/       the rules: Walker, Stick, Runner, Pilot, physics, solids, cameras' maths
  World/          places and what lives in them: Course, Place, roaming, people, animals
  Rendering/      RealityKit: scene building, materials, lighting, entity builders
  DesignSystem/   ceramic tiles, buttons, HUD pieces, banners, type and colour
  Features/       one folder per screen: Map, Album, Pause, Result, Onboarding
  Services/       save, sound, haptics, pace measuring, localization helpers
  Resources/      asset catalogs and string catalogs (Data/ and Sound/ stay as they are)
```

Done Dec 31: `Play/` split into `Core/`, `Gameplay/` and `World/`; `Scene/`
became `Rendering/`; screens moved to `Features/`; `Style.swift` and
`Drawing.swift` are `DesignSystem/`; `Feel`, `Pace` and `Save` are `Services/`. Names keep
the game's own language - a file is renamed only when its responsibility
changes, never for fashion.

## Rules

1. **Dependencies point one way.** `Core` knows nothing. `Gameplay` and
   `World` are plain Swift (Foundation and simd only) so they run and are
   tested on Linux, and Android mirrors their rules and constants.
   `Rendering` reads `World`; `Features` and `App` sit on top. Nothing in
   `Gameplay` imports SwiftUI or RealityKit.
2. **One type per file**, named for the type. Extensions live in
   `Type+Topic.swift` beside it. A file past roughly 300 lines is split by
   responsibility, not by line count alone.
3. **Reusable parts are extracted once**: ceramic tile, button, HUD pill and
   banner in `DesignSystem/`; easing and curves in `Core/`; stick constants in
   `Gameplay/Stick.swift` (the one place Android mirrors); material factory
   and entity builders in `Rendering/`; people and animal builders shared by
   every place.
4. **Value types by default**, classes only for identity or shared mutable
   state. Protocols only where there is real reuse or a test seam - not for
   ceremony. Access control says what is public to the rest of the app;
   `private` is the default inside a file.
5. **No behaviour change in a move.** A pure-move commit moves files with
   `git mv`, updates the check scripts, and says what moved. Fixes and
   refactors of logic are separate commits.
6. **The Xcode project is folder-synchronized**, so a move inside
   `JerusalemCat/` needs no project edit. The Linux checks copy Swift files
   recursively, so depth does not matter to them.
7. **Shared with Android**: rules, constants and data formats are documented
   where they live (`Stick.swift`, `Course.swift`, `Save.swift`), and a change
   there notes what Android must mirror.

> **State on 1 January 2027.** The tree above is what is there. `Features/` has Album, Home, Map, Onboarding, Opening, Pause, Play and Settings. The parts of the menus are in `DesignSystem/Street.swift`. `Places` and data are made by `ios/tools`, never by hand.

## Audit, Dec 31

- 66 Swift files, about 8,000 lines. Largest: `Play/Loose.swift` (486),
  `Play/Runner.swift` (411), `Scene/World.swift` (294), `App/GameView.swift`
  (284), `Play/CatPose.swift` (278). These are the first split candidates,
  after the folder moves settle.
- `Play/` is already plain Swift and Linux-testable; that boundary is kept.
- Duplication found: easing helpers in several files, material creation in
  `World` and `CourseThings`, HUD pieces inline in `GameView`. Each gets one
  home as its folder is made.
