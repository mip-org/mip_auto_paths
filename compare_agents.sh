#!/usr/bin/env bash
# Compare agent-authored mip.yaml files (agent_runs/<name>/mip.yaml) against
# the non-AI detector, with the channel ground truth as referee.
#   ./compare_agents.sh              # every run dir that has a mip.yaml
#   ./compare_agents.sh distmesh ... # subset
set -eu
cd "$(dirname "$0")"

if [ $# -gt 0 ]; then
    names=("$@")
else
    names=()
    for d in agent_runs/*/; do
        n=$(basename "$d")
        [ "$n" = ".gt" ] && continue
        [ -f "$d/mip.yaml" ] && names+=("$n")
    done
fi

list=$(printf "'%s', " "${names[@]}")
echo "compare_agents({${list%, }});" > .driver.m

exec numbl run .driver.m \
    --path harness --path harness/shims --path . --path ../mip
