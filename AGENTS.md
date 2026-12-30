# Instructions for every agent on this branch

Read this first, whoever you are: an AI agent or a person. **This branch, `claude/native-ios-game`, is the home of the native game**: its code, tasks and plan are managed here and nowhere else.

| You want | It is in |
|---|---|
| what is being done now, what is next, what is done and tested | [TASKS.md](TASKS.md), the only task list |
| why it is built this way, the platforms, the risks | [docs/native-plan.md](docs/native-plan.md), the only plan of the game for Apple's devices |
| the Android plan, step by step, with what counts as done | [docs/android-plan.md](docs/android-plan.md) |
| the Android app: how to build it and get it | [android/README.md](android/README.md) |
| how to run it, how the code is laid out, every test and tool | [ios/README.md](ios/README.md) |

## The first principle

**Real physics, real streets. Realism is what matters most, down to the small details.** Idan, Dec 30: "פיזיקליות אמיתית, רחוב אמיתי, הריאליסטיות הכי הכי חשובה, זה הדבר שהכי מגניב, הירידה לפרטים הקטנים" (true physics, a true street, realism matters most of all, it is the coolest thing, going down to the small details). Weigh every choice by it:

- What the cat touches behaves as the real thing would: weight, friction and bounce by its material. It answers the cat and never blocks it, so the rules of a run and their recordings stay as they are.
- A place is checked against its sources (the map, photographs, the city's own pages) before it is built. What is not known is written down as not known, never invented.
- A detail earns its place where the eye meets it, and its cost in frames is written beside it.

## 1. What is where

- **Work only in `ios/` and in the documents above.** The app is in `ios/JerusalemCat`, its data in `ios/Data`, the tools that make the data in `ios/tools`.
- **Everything else at the root** (`*.js`, `a/`, `g/`, `s/`, `f/`, `ui/`, `tools/`) is a copy of the browser game. The tools in `ios/tools` read the places, the rules and the map out of it, so it stays, and it is not changed here.
- **The browser game lives on `main`**, with task files of its own. A push to `main` publishes the website, so nothing from this branch is pushed or merged there.
- **Android lives on `claude/android`**, in `android/`, with its own part of TASKS.md. It starts from this branch and takes its data from `ios/Data`, so `ios/` is not changed there.
- `claude/native-ios-concept` is closed.

## 2. Before you start

1. `git fetch`, then `git pull --rebase`. Never start from an old copy.
2. Read **Working now** at the top of [TASKS.md](TASKS.md).
   - "nobody": write your agent's name, the task and the hour there, and push **before** you work.
   - Somebody else: leave their files alone. After 12 hours without a commit, ask Idan.
   - If the push is refused, somebody was faster. Pull and read again.
3. Take the first open item under **Next**. Do not invent another task.

## 3. While you work, and when you stop

1. One small step, a test, a commit, a push. Then the next one, so that work can stop at any moment.
2. The branch always builds. Work that does not build stays with you.
3. Every commit is in English and names the agent that made it.
4. With every pushed step, **also when you stop half way**, update TASKS.md: what was done, how it was tested, what was *not* tested, and what is next. When you leave, set **Working now** to "nobody".
5. Never `push --force`, and never delete another agent's work.
6. No pull request unless Idan asks for one.

## 4. Language

- Documents, tasks, plans, comments, commit messages: **English**.
- The game itself: **Hebrew and English**. Every text a player sees exists in both.
- Answers to Idan: Hebrew, short, and plain about what was tested and what was not.

## 5. Idan's rules

- Simple code at a professional level. Use again what is there already.
- The native game has to beat the browser game in every area.
- One game for iPhone, iPad, Mac and Apple TV, with touch, tilt, keyboard and game controller. Android is a second app, begun on Dec 30 on Idan's word.
- Ask before a new idea, a payment, or a big change in look or control.
- Jerusalem of today, as true to life as can be. The cat never runs on holy buildings. Roofs have only cats and doves on them.
- Movements are gentle, always: the run, the air, the glide and the camera. The game answers the player at once.
- **The repository is public:** no personal details, passwords, keys, or pictures and videos from Idan's devices.
- The map credit (OpenStreetMap contributors, Overture Maps Foundation) stays visible in the game.
- Never copy a character, name, picture or sound from another game.
- Signing, developer accounts, stores and payments are Idan's alone.
- Only Idan can test on a device. Do not write that something works on one before Idan has said so.

## 6. An agent without access to the repository, such as a plain chat

The repository is public, so a chat that opens links can read it. If it cannot, Idan pastes this file, TASKS.md and the files that the next item names. The chat does **one small step** and gives back every changed file **whole** with its path, a commit message with its own name, what to test, what it did not test, and the new lines for TASKS.md. An agent with access reads that, runs the tests, and pushes.
