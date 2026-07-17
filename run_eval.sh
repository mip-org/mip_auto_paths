#!/usr/bin/env bash
# Run the evaluation under numbl (no MATLAB required).
#   ./run_eval.sh                 # all samples
#   ./run_eval.sh manopt@8.0.0 chebfun@5.7.0   # subset
set -eu
cd "$(dirname "$0")"
MIP_REPO=../mip

if [ $# -gt 0 ]; then
    ids=$(printf "'%s', " "$@")
    echo "evaluate_all({${ids%, }});" > .driver.m
else
    echo "evaluate_all();" > .driver.m
fi

exec numbl run .driver.m \
    --path harness --path harness/shims --path . --path "$MIP_REPO"
