#!/bin/sh
set -o pipefail

# Optimize, bound as optimizer, makes the picture smaller on its way to the clipboard. Esc prints nothing, and empty
# bytes pass through each step and copy nothing.
openspot screen shot area - | openspot run optimizer.optimize | openspot clipboard copy || exit 1
