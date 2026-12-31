# The binary data, and how it is regenerated

> Historical instructions. The workflow mentioned below was absent at the roaming migration. Use [the exporter guide](../legacy/web/README.md) for web-derived data or regenerate and verify the [loose pack](ROAMING.md) directly. The new pack has 13 pieces.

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

## The workflow file (add once, the agent cannot push it: 403, no workflows permission)

Create `.github/workflows/regen-data.yml` with exactly:

```yaml
# Regenerate the binary game data in CI and commit it back.
# Why: snapshot pushes from the agent are UTF-8 text only and cannot carry
# .mesh/.things binaries. This job runs the same tools documented in
# ios/README.md ("Making the data") on a GitHub runner and commits the
# result with GITHUB_TOKEN. It runs only when dispatched by hand.
# One-time setup by Idan: Settings -> Actions -> General -> Workflow
# permissions -> "Read and write permissions". Agent: Pixel (Muse by Meta).
name: Regenerate binary data
on:
  workflow_dispatch:
    inputs:
      scope:
        description: What to regenerate
        type: choice
        default: things
        options:
          - things        # loose.things (nine pieces), waterbirds (soft duck), beasts
          - course-11     # evening market: puddles in 11.mesh
          - course-5      # Yemin Moshe: gardens green again
          - heavy-8-10    # Mount Scopus and the zoo, grove LOD re-export
          - roaming       # Nahlaot joined to the market as one world
          - all
permissions:
  contents: write
concurrency: regen-data
jobs:
  regen:
    runs-on: ubuntu-latest
    timeout-minutes: 120
    steps:
      - uses: actions/checkout@v4
        with:
          ref: claude/native-ios-game
      - uses: actions/setup-node@v4
        with:
          node-version: 20
      - uses: actions/setup-python@v5
        with:
          python-version: "3.12"
      - name: Tools' needs (numpy, Pillow, a C++ compiler is on the runner)
        run: pip install numpy pillow
      - name: Things (no browser needed)
        if: contains(fromJSON('["things","all"]'), inputs.scope)
        run: |
          python3 ios/tools/loose.py
          python3 ios/tools/waterbirds.py
          python3 ios/tools/beasts.py
      - name: Browser for the exporters
        if: inputs.scope != 'things'
        run: |
          npm install --no-save playwright
          npx playwright install --with-deps chromium
          python3 -m http.server 8123 &
          sleep 2
      - name: Course 11 (puddles)
        if: contains(fromJSON('["course-11","all"]'), inputs.scope)
        run: node ios/tools/export.js /tmp/raw11 11 && python3 ios/tools/pack.py /tmp/raw11 ios/Data 11
      - name: Course 5 (gardens)
        if: contains(fromJSON('["course-5","all"]'), inputs.scope)
        run: node ios/tools/export.js /tmp/raw5 5 && python3 ios/tools/pack.py /tmp/raw5 ios/Data 5
      - name: Heavy places 8 and 10
        if: contains(fromJSON('["heavy-8-10","all"]'), inputs.scope)
        run: |
          node ios/tools/export.js /tmp/raw8 8 && python3 ios/tools/pack.py /tmp/raw8 ios/Data 8
          node ios/tools/export.js /tmp/raw10 10 && python3 ios/tools/pack.py /tmp/raw10 ios/Data 10
      - name: Roaming joined to the market
        if: contains(fromJSON('["roaming","all"]'), inputs.scope)
        run: node ios/tools/export.js /tmp/raw && python3 ios/tools/pack.py /tmp/raw ios/Data
      - name: Commit what changed
        run: |
          git config user.name "github-actions[bot]"
          git config user.email "github-actions[bot]@users.noreply.github.com"
          git add ios/Data
          if git diff --cached --quiet; then echo "nothing changed"; exit 0; fi
          git commit -m "Regenerate binary data (${{ inputs.scope }})" -m "Agent: Pixel (Muse by Meta)"
          git push origin claude/native-ios-game
```
