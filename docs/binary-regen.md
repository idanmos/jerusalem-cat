# The binary data, and how it is regenerated

Snapshot pushes from the agent carry UTF-8 text only, so `.mesh` and
`.things` files cannot ride them. The route that works:
`.github/workflows/regen-data.yml`, dispatched by hand, runs the same
tools as `ios/README.md` ("Making the data") on a GitHub runner and
commits the binaries back to `claude/native-ios-game` with
`GITHUB_TOKEN`. Agent: Pixel (Muse by Meta).

## One-time setup (Idan)

GitHub repository -> Settings -> Actions -> General -> Workflow
permissions -> **Read and write permissions** -> Save. Then Actions ->
"Regenerate binary data" -> Run workflow, pick a scope.

## Scopes, and what each one closes

| Scope | Tools | Closes |
|---|---|---|
| `things` | `loose.py`, `waterbirds.py`, `beasts.py` | loose shapes at real sizes (nine pieces), the softer duck |
| `course-11` | `export.js 11` + `pack.py 11` | puddles mirroring the lamps in the evening market |
| `course-5` | `export.js 5` + `pack.py 5` | Yemin Moshe gardens green again |
| `heavy-8-10` | `export.js`/`pack.py` 8 and 10 | grove LOD re-export; re-measure packed/open after |
| `roaming` | `export.js` + `pack.py` | Nahlaot joined to Mahane Yehuda as one world |
| `all` | everything above | all of it, longest run |

Not covered, on purpose: Sacher Park dogs need a dog shape written
first (no tool makes one yet; a squashed gazelle breaks the realism
bar), and train-door cutouts need exporter work before a regen helps.

## After a run

Pull, build in Xcode, and check the place on the iPhone. A green run
proves the tools ran and committed; it does not prove the place looks
right. Sizes before/after belong in TASKS.md.
