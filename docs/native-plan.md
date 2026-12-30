# The plan: one native game

Written Dec 29, 2026, rewritten in English Dec 30, when iPad, Mac, Apple TV, keyboard and controller were added. What is done and what is next is only in [TASKS.md](../TASKS.md).

How to read it: a link is a source. *(judgment)* is ours, not a checked fact. *(measured)* was measured here.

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
| **Size.** 14 to 24 MB a place *(measured)* | up to 25 MB packed for a place, 300 for the whole game |
| **Many builds, one tester.** Xcode does not run where the agents work | small versions, a type check of the whole app, and Idan's errors come first |
| **Four platforms drift apart** | differences only in the small types above, never in the rules |
| **Apple TV's chip and memory** | it comes last, with a level of its own |
| **A controller that nobody here has** | the standard profile only; the keyboard proves the same layer |

## Android

Begun on Dec 30, on the branch `claude/android`: [android/README.md](../android/README.md).

1. A short trial on the Xiaomi 15C: one alley, and the cat with fur. Go on only with a steady 30.
2. The shared data, and the rules in Kotlin against the same recordings.
3. Nahlaot, then the other places, which are ready as data.

[Filament](https://github.com/google/filament/blob/main/README.md) draws with OpenGL ES, Vulkan and WebGPU; its [materials](https://google.github.io/filament/main/materials.html) are compiled ahead. The [Xiaomi 15C's list](https://www.mi.com/global/product/redmi-15c/specs) has no gyroscope, so tilt there goes by the accelerometer. Vulkan is the preferred interface, but only 85% of devices have it ([Android](https://developer.android.com/games/develop/vulkan/overview)). Check versions again before starting: most pages were read in December 2026.

## Decided against

Wrapping the browser game with Capacitor, and moving to Unity, Godot or Unreal. That research, and the one about AI tools for models, stays with the browser game on [`main`](https://github.com/idanmos/jerusalem-cat/blob/main/docs/research.md).
