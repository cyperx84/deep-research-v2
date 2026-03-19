#!/bin/bash
# deep-research worker task template
# Usage: bash scripts/worker.sh <query> <perspective> <slug> <output_dir>
#
# This is a reference template. In practice, workers are spawned via sessions_spawn
# with the task prompt from SKILL.md. This script exists for manual testing.

set -euo pipefail

QUERY="${1:?Usage: worker.sh <query> <perspective> <slug> <output_dir>}"
PERSPECTIVE="${2:?}"
SLUG="${3:?}"
OUTPUT_DIR="${4:-research/active/$SLUG}"

mkdir -p "$OUTPUT_DIR"

# Check if this query was already researched (idempotency)
if [ -f "$OUTPUT_DIR/sources.json" ]; then
  if grep -q "\"query\": \"$QUERY\"" "$OUTPUT_DIR/sources.json" 2>/dev/null; then
    echo "SKIP: query already researched: $QUERY"
    exit 0
  fi
fi

echo "WORKER: searching for '$QUERY' (perspective: $PERSPECTIVE)"
echo "Output dir: $OUTPUT_DIR"
echo ""
echo "In production, this would be called via sessions_spawn with the worker prompt."
echo "See SKILL.md Step 3 for the full worker task template."
