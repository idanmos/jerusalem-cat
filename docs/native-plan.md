# The plan: one native game

Written Dec 29, 2026, rewritten in English Dec 30, when iPad, Mac, Apple TV, keyboard and controller were added. What is done and what is next is only in [TASKS.md](../TASKS.md).

How to read it: a link is a source. *(judgment)* is ours, not a checked fact. *(measured)* was measured here.

## Current native scope, January 2

Preview 40 is built. Preview 39 remains the last verified phone install. The game opens in Nahlaot. One continuous walk crosses Agrippas into Mahane Yehuda. The map offers twelve optional offline races. Sprints use jumps and dove recovery. Full courses and exploration retain manual glide. Preserve the same album and race records across modes.

The [live queue](../TASKS.md#next) sets priorities. For the next street connection, first compare scale, ground height, protected roofs and walkable surfaces with [the joined street](ROAMING.md). Validate both directions with the same walker, then measure the cost on device before adding more geometry. Keep race sets separate until their physical coordinates match.

> **Historical state on 1 January 2027.** The decision below stands. Android and the store wait for the owner, and only Nahlaot is played. The Mac of the owner builds everything now, so the part "When the Mac is there" is done but for looking at the Mac and Apple TV versions. `Play/` and `Scene/` are now `Core/`, `Gameplay/`, `World/` and `Rendering/`. Speed on the owner's phone: [TASKS](../TASKS.md), item 2.

## The decision

**One game for Apple's devices, in one project:** iPhone, iPad, Mac, Apple TV. Swift, SwiftUI and RealityKit, with Metal of our own only where it is needed. Idan chose this over wrapping the browser game in an app (Dec 29). Android comes later and only on Idan's word: a second app in Kotlin with Filament, reading the same data and passing the same recordings.

- **Shared by everything:** the places, courses, light, pictures, sounds, texts, and the recordings that prove the rules.
- **Shared by Apple's four:** all of `Play/` and `Scene/`, and most of `App/`.
- **Different on each:** the hands (touch, tilt, keyboard, controller, remote), haptics, the size of text and buttons, the level of detail.

## Apple's four platforms

`RealityView`, its camera content, `LowLevelMesh` and `CustomMaterial` are documented for iOS and iPadOS 18, macOS 15 and tvOS 26 ([RealityView](https://developer.apple.com/documentation/realitykit/realityview), [LowLevelMesh](https://developer.apple.com/documentation/realitykit/lowlevelmesh), [CustomMaterial](https://developer.apple.com/documentation/realitykit/custommaterial)). That the interface exists does not prove that the shaders run the same on each.

| | iPhone | iPad | Mac | Apple TV |
|---|---|---|---|---|
| From | iOS 18 | iPadOS 18 | macOS 15 | tvOS 26 |
| Steering | thumb, strokes, tilt; keyboard and controller | the same | keyboard, mouse, controller | Siri Remote, controller |
| Haptics | yes | only in a controller | only in a controller | only in a controller |
| Screen | upright and wide | any window size | any window size, full screen | 1080p first, seen from the sofa |
| Aim | a steady 60 on iPhone 16, 120 on Pro if it is worth it | the same | 60 | 60 at 1080p *(judgment)* |

**One multiplatform target** *(judgment)*, with the few differences in one file, `Machine.swift`, and in the hands: the pad of touches, the keys, the tilt. An Apple TV has another root (`JerusalemCatApp.swift`), because only a `GCEventViewController` there can say whose the remote is. A Mac gets its keys from the window's events and not from GameController, so that it does not beep at them. If the target does not hold for all four, the simplest split is a second target over the same folders, and the reason is written here.

**One input layer.** Whatever is in the hand fills the same `Hands`: a stick, a jump, a stroke, a drag. The rules never know where it came from.

## How deep into Metal

| Depth | What | When |
|---|---|---|
| 1 | RealityKit alone | most of the world |
| 2 | our own shaders, and `LowLevelMesh` filled by compute | fur, stone, leaves, people. **We are here** |
| 3 | [`LowLevelRenderer`](https://developer.apple.com/documentation/realitykit/lowlevelrenderer), iOS 27 only: RealityKit's renderer inside our own Metal commands | only if depth 2 does not reach the speed |
| 4 | an engine of our own | no: a lot of work for nothing a player sees *(judgment)* |

Learned on the way *(measured)*: `set_opacity` alone does not cut in an opaque material, only `discard_fragment` does. RealityKit makes a draw call for every mesh, so what lies close together and shares a material is one mesh. Work that waits for RealityKit moves on once a picture, so everything that can load together does.

## Against the browser

The native game has to be better in every area. "Better" is written only where the code or a device shows it.

| Area | Browser | Native | State |
|---|---|---|---|
| Smoothness | up to 60 | 57 to 60 in Idan's video, single pictures of 25 to 33 ms; lighter since | to measure |
| Light | sun, sky, a shadow map | the same sun, with light from the walls and the sky's shade worked out ahead for every point | to look at |
| Fur | 16 layers | 28 layers in the free roaming, 15 on a course, wind and a shine at the edges, on the GPU | to look at |
| Houses | pictures on the walls of the map's houses | windows, doors, bars and gutters with real depth near the way | to look at |
| Steering | stick, strokes, tilt | the same three, then keyboard and controller | to play |
| Sound | the same sounds, from nowhere | sounds come from their place; a kitten can be found by ear | to hear |
| Haptics | none on an iPhone | jump, landing, claws, purring | better |
| Loading | depends on the network | everything is on the device | to measure |
| Content | every place, evening, album | see TASKS.md | behind |

## Levels of detail

Aims to start from *(judgment)*; measuring changes them.

| | iPhone 18 Pro Max, Mac | iPhone 16, iPad | Apple TV |
|---|---|---|---|
| Fur of the hero, others, on a course | 15, 7 | 15, 7 | fewer, if needed |
| Shadows of the live sun | 46 m | 46 m | shorter, if needed |
| Size of the picture | full | full | 1080p |

## Rules: written once for Apple, proven by recordings

The browser game is played with fixed keys and the cat's place is kept for every moment. The Swift code gets the same keys and has to arrive at the same place. No change of a rule goes in without new recordings.

For Android later: the rules are written a second time and pass the same recordings. Kotlin Multiplatform is stable ([JetBrains](https://kotlinlang.org/docs/multiplatform/kmp-for-ios.html)), but it would mean rewriting Swift that works, and Swift reaches it over an Objective-C bridge. If the rules grow a lot, or the same bug is fixed twice again and again, first look at Swift on Android, which has an official kit since Swift 6.3 ([InfoQ](https://www.infoq.com/news/2026/04/swift-6-3-android-c-interop)): `Play/` already runs on Linux *(measured)*.

## Risks

| Risk | What we do |
|---|---|
| **Size.** 14 to 24 MB a place *(measured)* | up to 26 MB packed for a place; the whole game and downloads: [realism.md](realism.md), "Weight" |
| **Many builds, one tester.** Xcode does not run where the agents work | small versions, a type check of the whole app, and Idan's errors come first |
| **Four platforms drift apart** | differences only in the small types above, never in the rules |
| **Apple TV's chip and memory** | it comes last, with a level of its own |
| **A controller that nobody here has** | the standard profile only; the keyboard proves the same layer |

| **Many figures and things at once** | budgets in [living-things.md](living-things.md) and [realism.md](realism.md), measured in the first build |

## When the Mac is there

Everything since Idan's video of Dec 30 was only type-checked against stand-ins and tested as rules on Linux. In this order:

1. Pull, open `ios/JerusalemCat.xcodeproj`, build for the iPhone. Build errors go first, before any new work.
2. Play one minute of Nahlaot, then touch the speed line at the top: it copies the numbers for loading, frames and memory.
3. The list "Waiting for a device" in [TASKS.md](../TASKS.md), from the top.
4. My Mac, then an iPad, then the Apple TV or their simulators. Neither the Mac's nor the TV's version was ever built.

## The store

*(judgment, except where marked)* Near release, not before.

- **The flying cat** over the Old City (`ios/tools/picture.py`, any size) is for the README, headers and promotion. Idan likes it. It is a render, and says so wherever it is shown as part of the game.
- **Screenshots have to be real**, taken on devices or in the simulator, in Hebrew and in English, for each of the four devices. Suggested six: a leap over Nahlaot, the cape over the Old City, a gazelle that lifts its head, the free roaming with somebody bending down to the cat, the market in the evening, the map.
- **The sizes Apple asks for** (read Dec 31 from guides to Apple's screenshot specifications, checked by them in November and December 2026; read Apple's own page again before uploading): one set per device family is required, 1 to 10 pictures each, JPEG or PNG with no alpha, and a missing size is filled by scaling a larger set down.

  | Device | Required set (portrait; landscape is the pair reversed) | Also accepted |
  |---|---|---|
  | iPhone | 1206 x 2622 or 1179 x 2556 (Dynamic Island, medium) | 1320 x 2868 (large, Idan's iPhone 18 Pro Max), 1284 x 2778, 1170 x 2532 and older |
  | iPad | 2064 x 2752 or 2048 x 2732 (13-inch) | 1668 x 2420 and the other 11-inch sizes |
  | Mac | one of 2880 x 1800, 2560 x 1600, 1440 x 900, 1280 x 800 | |
  | Apple TV | 3840 x 2160 or 1920 x 1080 | |

  From April 2027, apps built with the iOS 27.1 SDK or later also need the iPhone Duo sets (1398 x 2034 outer, 2007 x 2853 inner), by the same guides. Not yet: this game is built with an older SDK, and the date is Apple's to move.
- **Taking them:** the six suggested scenes above, in Hebrew and in English, upright on the iPhone (the game is played upright and on its side; upright is the first picture a player sees), wide on the Mac and the TV. The gazelle scene wants the herd close: from the way the birds and gazelles are real-sized and small in the picture, so it is taken where the way passes a meadow, not across the lake. Previewer renders at these aspect ratios were made Dec 31 as a composition check only; they are renders, not screenshots, and never go to the store.
- Signing, the paid account and the store itself are Idan's.

## Android, when Idan says so

1. A short trial on the Xiaomi 15C: one alley, and the cat with fur. Go on only with a steady 30.
2. The shared data, and the rules in Kotlin against the same recordings.
3. Nahlaot, then the other places, which are ready as data.

[Filament](https://github.com/google/filament/blob/main/README.md) draws with OpenGL ES, Vulkan and WebGPU; its [materials](https://google.github.io/filament/main/materials.html) are compiled ahead. The [Xiaomi 15C's list](https://www.mi.com/global/product/redmi-15c/specs) has no gyroscope, so tilt there goes by the accelerometer. Vulkan is the preferred interface, but only 85% of devices have it ([Android](https://developer.android.com/games/develop/vulkan/overview)). Check versions again before starting: most pages were read in December 2026.

## Decided against

Wrapping the browser game with Capacitor, and moving to Unity, Godot or Unreal. That research, and the one about AI tools for models, stays with the browser game on [`main`](https://github.com/idanmos/jerusalem-cat/blob/main/docs/research.md).
