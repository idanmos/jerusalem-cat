# Jerusalem Cat | Current handoff

Updated 31 December 2026 by ChatGPT (OpenAI). Branch `claude/native-ios-game`. Last gameplay source reviewed for this handoff: [849b7dc](https://github.com/idanmos/jerusalem-cat/commit/849b7dcd24fece5da68c89d6defddfce8b818df3). Documentation may be ahead. Check Git before editing. This file is the current snapshot. [TASKS](../TASKS.md) owns all open work and the single live claim.

## Start here without a chat transcript

1. Read [agent rules](../AGENTS.md), then the **Working now** line and **Next, in this order** in [TASKS](../TASKS.md). Check the actual branch and local changes before claiming. Do not erase local changes. Do not publish native work to main or edit Android.
2. Read the [current direction, movement research, UI, device protocol](ROAMING.md) and the [original studio review and 60 checks](GAME_DIRECTION.md). Free exploration supersedes older numbered-course plans. Keep the archived research available for comparison.
3. Check [build instructions](../ios/README.md), [architecture](architecture.md), [asset regeneration](binary-regen.md), [street physics](realism.md), [population](living-things.md) and [neighborhood history](free-roaming.md) as needed. The [Muse snapshot](HANDOFF-2026-12-31.md) records earlier state only.
4. Claim in TASKS according to AGENTS. At each stopping point update the current snapshot, milestone ledger and queue, preserve decisions and evidence in Markdown, commit, push and verify. Leave the active owner as nobody when finished. Read-only reviewers should report gaps without claiming completed changes.

## What the owner wants

A native, single-player exploration game seen from a cat's height. Climbing, jumping and remaining fully supported are central. A recognizable Jerusalem courtyard should reward curiosity from street to roof and back. Keep the screen quiet, the controls readable and the world navigable without mandatory checkpoints. Finish Nahlaot first. Reuse proven mechanics across distinct locations later. The title and sunset cat icon in ROAMING are proposals only.

## Where work stopped

A first two-way ascent has been implemented on the kitten house. The owner previously reported failed and partial bench mounts on an iPhone. The exact tested SHA is unknown. No newer device pass has been recorded. Do not mark this resolved until an actual build demonstrates controlled approaches, full contact, sustained rest, camera clearance, renewed movement, descent and return. Old wall climb is deliberately retained. The new layout is fictional gameplay dressing on a mapped wall. No city-wide coverage is implied.

First verification in a clean checkout on a Mac with Xcode and the Metal tools:

```sh
git status --short --branch
git log -5 --oneline
sh ios/tools/verify-native.sh
```

Look at individual results, including diagnostic sweeps that can print misses yet exit zero. Then test on iPhone using the [courtyard walkthrough](ROAMING.md#courtyard-ascent-and-evidence-31-december-2026). For bench reports record which mesh, approach angle, stick, jump timing and build. Preserve public summaries only. Record the result under the corresponding TASKS item.

## Code map

| Responsibility | Primary source |
|---|---|
| Loading, scene transitions, listener and ambient playback | [Game](../ios/JerusalemCat/App/Game.swift), [Feel](../ios/JerusalemCat/Services/Feel.swift) |
| Thumb coordinates, world direction, prop snapshot, NPC interaction | [Roaming](../ios/JerusalemCat/App/Roaming.swift), [Life](../ios/JerusalemCat/World/Life.swift) |
| Surface selection, collision, moving props | [Place](../ios/JerusalemCat/World/Place.swift), [Loose](../ios/JerusalemCat/Gameplay/Loose.swift) |
| Movement, landing, posture and camera | [Walker](../ios/JerusalemCat/Gameplay/Walker.swift), [CatPose](../ios/JerusalemCat/Gameplay/CatPose.swift), [FollowCamera](../ios/JerusalemCat/Gameplay/FollowCamera.swift) |
| Facade layout, material batches and kitten activity | [CourtyardLedges](../ios/JerusalemCat/World/CourtyardLedges.swift), [LedgeModels](../ios/JerusalemCat/Rendering/LedgeModels.swift), [Courtyard](../ios/JerusalemCat/Gameplay/Courtyard.swift) |
| Static checks, movement harness, Mac entry point | [Python](../ios/tools/native-regressions.py), [Swift](../ios/tools/linux/main.swift), [verification](../ios/tools/verify-native.sh) |

## Milestone ledger

Use `git log --format='%h %s%n%b' -- ios docs AGENTS.md TASKS.md` for the complete record including claims. The rows below summarize verified commit messages and context, not authorship of every underlying line.

| Source | Agent | Change |
|---|---|---|
| Through abcda50 | Claude began native work per owner, Pixel (Muse by Meta) recorded the handoff | Historic scene, physics and project notes. See dated snapshot for scope and limitations. |
| 9e3052b, f48b2ef, 4bb2ddb | ChatGPT (OpenAI) | Lighting, cloth, scene lifetime, touch, tree descent, scoring and camera |
| 2ce5d6b, 260064a | ChatGPT (OpenAI) | HUD syntax, street cat branch, observation declarations |
| 35ea2d4, d2df9d0 | ChatGPT (OpenAI) | Courtyard kitten and return, design review and research |
| fd1ac64, cee2b0a | ChatGPT (OpenAI) | Roaming-only entry, props, initial mount, UI and legacy web separation |
| daeef59, 1721b76, ad24aaf | ChatGPT (OpenAI) | Mount probes, listener timing, alignment along wall-backed benches |
| 166b123 | ChatGPT (OpenAI) | Compact contact, four support samples, held input, prop loss, tree hold, fast falls |
| 50c6534, 849b7dc | ChatGPT (OpenAI) | Eight visible surfaces, reverse traversal, camera framing, real roof edge, plinth contact and tests |

## Verification at handoff

- Passed here: 16 Python contract and numerical tests including 364 bench projection cases and 1,616 facade trajectory samples, source audit (69 Swift files, 161 bilingual texts), fixture structure check (36 recordings, 217,616 steps), shell syntax and delimiter checks.
- Pending: compiler, Xcode build, actual Swift simulation including 20/30/60/120 Hz courtyard exercise, Metal and rendering, iPhone touch, performance, thermal load and audio. Fixture structure is not replay parity. The container had no Swift compiler or Xcode.
- For every future entry include agent, scope, base and delivered source, test commands, observed outcome, unverified cases, rollback boundary and a link to the next live task. To isolate this prototype compare with 166b123 in a separate checkout. Never reset another agent's working copy.
