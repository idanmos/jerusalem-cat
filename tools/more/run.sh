#!/bin/bash
# tools/more/run.sh tool.js args : a tool on the bench without a browser, from the root of the repository. DIR= runs it on another copy of the game
# once before: npm install --no-save jsdom @napi-rs/canvas gl@next
here=$(cd "$(dirname "$0")/../.." && pwd); cd "${DIR:-$here}"; NODE_PATH=$here/tools/bench:$here/node_modules exec node "$@"
