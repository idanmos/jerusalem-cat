# Instructions for every agent on this branch

> **Start every session with [CONTINUE.md](docs/CONTINUE.md)** for current scope, evidence, owners, history and the exact stopping point. [TASKS.md](TASKS.md) is the only live queue.

> **Current direction for all agents** - Read [Roaming, movement and interface](docs/ROAMING.md) before changing anything. Free exploration is the default. The separate Races tab on the map is optional as of January 2. Keep saved records, reusable mechanics and tests. Follow [TASKS.md](TASKS.md) for the active queue.

> **Required reading for every agent before planning, editing or reviewing:** [Jerusalem Cat - game direction, research, courtyard playtest and 60 review checks](docs/GAME_DIRECTION.md). Proposals require approval. AGENTS governs the branch and TASKS remains the only work queue.

Read this first, whoever you are: an AI agent or a person. **This branch, `claude/native-ios-game`, is the home of the native game**: its code, tasks and plan are managed here and nowhere else.

| You want | It is in |
|---|---|
| what is being done now, what is next, what is open | [TASKS.md](TASKS.md), the only task list |
| how it stands right now, commands, what fails, traps | [docs/CONTINUE.md](docs/CONTINUE.md) |
| what the long session of 31 December and 1 January did, in short | [docs/SUMMARY-2027-01-01.md](docs/SUMMARY-2027-01-01.md) |
| what was done until 1 January 2027, how it was tested, every source, the plan of the retired courses | [docs/HISTORY.md](docs/HISTORY.md) |
| recovered lanes and historical experiments | [docs/lanes](docs/lanes) |
| why it is built this way, the platforms, the risks, the store | [docs/native-plan.md](docs/native-plan.md) |
| the free roaming and the market, step by step | [docs/free-roaming.md](docs/free-roaming.md) |
| people, animals, trains and cars: what each wants and how it answers | [docs/living-things.md](docs/living-things.md) |
| physics of things, what is not true to reality yet, the round of details, weight | [docs/realism.md](docs/realism.md) |
| how to run it, how the code is laid out, every test and tool | [ios/README.md](ios/README.md) |

## Permanent handoff requirement

Keep the project resumable without any chat history. Every agent updates the Markdown in the same branch as the work. Claim the work in TASKS before editing. For each delivery record the agent, decisions, affected files, commands, observed results, missing evidence and next reproducible action. Keep the current snapshot and milestone ledger in [CONTINUE](docs/CONTINUE.md) in sync at handoff. Use a preceding verified source SHA or git history, never guess the hash of a pending commit. Link research and record how it influenced a decision, with uncertainty. Mark obsolete material as historical and preserve it. Never paste private logs, tokens, device identifiers or private share links into this public repository. The owner authorized frequent small English commits and ordinary pushes for this recovery. Fetch before pushing and check the remote SHA afterwards. Keep future pushes within owner authorization.

## The first principle

**Real physics, real streets. Realism is what matters most, down to the small details.** Idan, Dec 30: "פיזיקליות אמיתית, רחוב אמיתי, הריאליסטיות הכי הכי חשובה, זה הדבר שהכי מגניב, הירידה לפרטים הקטנים" (true physics, a true street, realism matters most of all, it is the coolest thing, going down to the small details). And: "כל דבר חייב להיות נאמן למציאות, מכל בחינה" (everything has to be true to reality, in every respect). Weigh every choice by it:

- What the cat touches behaves as the real thing would: weight, friction and bounce by its material. It answers the cat and never blocks it, so the rules of a run and their recordings stay as they are.
- That goes for places, sizes, materials, the light of the hour and the season, plants, animals and how they move, people, sounds, weight and motion.
- Every new thing is checked against a real source (the map, photographs, the place's own pages) before it counts as done, and the source is noted in TASKS.md, or beside the part in the tool that makes it. Finished items move to HISTORY.md with their sources. What is not known is written down as not known, never invented.
- The cape, the glide and the pomegranates are the game itself, and stay. Everything around them is as in Jerusalem.
- A detail earns its place where the eye meets it, and its cost in frames is written beside it.

**The bar for polish and feel is the new Mario games on the Switch.** Idan, Dec 30: "ממש קח השראה ממריו החדים לסוויץ או דומיו, לזה יש לשאוף" (take inspiration from them or the like, that is what to aim for), and "הכל אמור להיות הרבה יותר יפה ולא בנאלי" (everything much more beautiful, not banal). How we read it: few things on the screen, clear shapes, an answer at once to every touch, a camera that shows where one is going, something to discover. The look stays real Jerusalem, and nothing is copied from any game.

**Everything that moves is alive.** Idan, Dec 30: every living figure, person, train or vehicle has to be an NPC. Nothing runs in a loop: it has somewhere to go, a pace and stops, and it notices the cat and answers as the real one would. All of them use one small base, `Play/Npc.swift`.

**Built once, used again everywhere.** Idan, Dec 30: it is important to reuse every object and everything that is built in the game. How we read it: one shared library, in which each model comes with its behaviour, physics and sound, in variants of size, colour and character, and the same models serve Android. Look there before you make anything new. An animal appears only where it really lives.

## 1. What is where

- **Work only in `ios/` and in the documents above.** The app is in `ios/JerusalemCat`, its data in `ios/Data`, the tools that make the data in `ios/tools`.
- The old browser entry files live in `legacy/web`. Shared textures, maps and offline tools remain at their existing paths. Run `sh ios/tools/prepare-export.sh` from the root before browser-based regeneration. See [the exporter guide](legacy/web/README.md).
- **The browser game lives on `main`**, with task files of its own. A push to `main` publishes the website, so nothing from this branch is pushed or merged there.
- `claude/native-ios-concept` is closed.

## 2. Before you start

1. `git status -sb`, `git log -5`, `git fetch origin`. Compare the native heads. Fast-forward only when safe. Preserve any other work.
2. Read **Working now** at the top of [TASKS.md](TASKS.md).
   - "nobody": write your agent's name, the task and the hour there **before** you work.
   - Somebody else: leave their files alone. After 12 hours without a commit, ask Idan.
3. Take the first open item under **Next**. Do not invent another task.

## 3. While you work, and when you stop

1. One small step, a test, a local commit. Then the next one, so that work can stop at any moment. Inspect `git diff --staged` before each commit. Push tested checkpoints when authorized.
2. The branch always builds. Work that does not build stays with you.
3. Every commit is in English and names the agent that made it.
4. With every step, **also when you stop half way**, update TASKS.md and the state in CONTINUE.md: what was done, how it was tested, what was *not* tested, and what is next. When you leave, set **Working now** to "nobody".
5. Never `push --force`, and never delete another agent's work.
6. No pull request unless Idan asks for one.

## 4. Language

- Documents, tasks, plans, comments, commit messages: **English**.
- The game itself: **Hebrew and English**. Every text a player sees exists in both.
- Answer the owner in Hebrew. Distinguish simulator checks, installations and actual device play.

## 5. Idan's rules

- Simple code at a professional level. Use again what is there already.
- The native game has to beat the browser game in every area.
- One game for iPhone, iPad, Mac and Apple TV, with touch, tilt, keyboard and game controller. **No Android** until Idan says so.
- Ask before a new idea, a payment, or a big change in look or control.
- Jerusalem of today, as true to life as can be. The cat never runs on holy buildings. Roofs have only cats and doves on them.
- Movements are gentle, always: the run, the air, the glide and the camera. The game answers the player at once.
- **Every object is like in real life** (31 December): the cat jumps on it, walks on it and gets off again. No invisible floors and no invisible walls.
- **Free roaming in Nahlaot is to be the perfect example**, true to the real neighborhood in every respect, with a few minutes of play in which one always knows what to do.
- **Preview 19 uses a courtyard print and native touch menus on iOS. The following describes the January 1 design** ([art direction](docs/ART_DIRECTION.md)): loading and pause are a painted iron shutter, buttons are enamel plates, the settings an electricity box, the album a wall of tiles. Buttons are opaque. The parts are in `DesignSystem/Street.swift`, drawn by `tools/street-art.py`.
- Installs on the owner's phone come at finished steps and **never open the game**. Report the delta from the previous install and measured results. Keep untested items explicit.
- The owner's own uncommitted files are never committed, reset or stashed: `project.pbxproj` (the signing team), `InfoPlist.xcstrings`, `project.xcworkspace/`.
- **The repository is public:** no personal details, passwords, keys, or pictures and videos from Idan's devices.
- The map credit (OpenStreetMap contributors, Overture Maps Foundation) shows on the loading screen, and with its links on the city map. Not on the play screen (Idan, Dec 30). OpenStreetMap allows a game to show it on a screen at the start, if it is easy to read and the details can be found later. Never take it out.
- Never copy a character, name, picture or sound from another game.
- Signing, developer accounts, stores and payments are Idan's alone.
- **No task groups while the game loads** (`withTaskGroup`): on an iPhone 18 Pro Max they brought the app down on the loading screen, though it built and passed every check here. Plain tasks, one after another, work.
- Only Idan can test on a device. Do not write that something works on one before Idan has said so.

## 6. An agent without access to the repository, such as a plain chat

The repository is public, so a chat that opens links can read it. If it cannot, Idan pastes this file, TASKS.md and the files that the next item names. The chat does **one small step** and gives back every changed file **whole** with its path, a commit message with its own name, what to test, what it did not test, and the new lines for TASKS.md. An agent with access reads that, runs the tests, and pushes.
