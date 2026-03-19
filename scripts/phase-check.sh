#!/bin/bash
# deep-research phase check — idempotency helper
# Usage: bash scripts/phase-check.sh <command> [args]
#
# Commands:
#   active              — List active research sessions
#   phase <slug> <phase> — Check if a phase is complete (exit 0=done, 1=not done)
#   sources <slug> <query> — Check if a query has been researched

set -euo pipefail

RESEARCH_DIR="${RESEARCH_DIR:-research}"

cmd="${1:-help}"
shift || true

case "$cmd" in
  active)
    if [ -d "$RESEARCH_DIR/active" ]; then
      for state_file in "$RESEARCH_DIR/active"/*/state.json; do
        if [ -f "$state_file" ]; then
          slug=$(basename "$(dirname "$state_file")")
          phase=$(grep -o '"phase": *"[^"]*"' "$state_file" | head -1 | cut -d'"' -f4)
          query=$(grep -o '"query": *"[^"]*"' "$state_file" | head -1 | cut -d'"' -f4)
          updated=$(grep -o '"updatedAt": *"[^"]*"' "$state_file" | head -1 | cut -d'"' -f4)
          echo "$state_file|$slug|$phase|$query|$updated"
        fi
      done
    fi
    ;;

  phase)
    slug="${1:?Usage: phase-check.sh phase <slug> <phase>}"
    phase="${2:?}"
    state_file="$RESEARCH_DIR/active/$slug/state.json"
    if [ -f "$state_file" ]; then
      # Check if phase status is "complete"
      status=$(grep -o "\"$phase\".*\"status\".*" "$state_file" | grep -o '"status": *"[^"]*"' | head -1 | cut -d'"' -f4)
      if [ "$status" = "complete" ]; then
        echo "COMPLETE: $slug/$phase"
        exit 0
      else
        echo "INCOMPLETE: $slug/$phase (status: $status)"
        exit 1
      fi
    else
      echo "NOT_FOUND: $slug"
      exit 1
    fi
    ;;

  sources)
    slug="${1:?Usage: phase-check.sh sources <slug> <query>}"
    query="${2:?}"
    sources_file="$RESEARCH_DIR/active/$slug/sources.json"
    if [ -f "$sources_file" ] && grep -q "\"query\": \"$query\"" "$sources_file" 2>/dev/null; then
      echo "RESEARCHED: $query"
      exit 0
    else
      echo "PENDING: $query"
      exit 1
    fi
    ;;

  *)
    echo "Usage: phase-check.sh {active|phase|sources} [args]"
    echo ""
    echo "Commands:"
    echo "  active                    List active research sessions"
    echo "  phase <slug> <phase>      Check if phase complete (plan|breadth|depth|synthesis|report)"
    echo "  sources <slug> <query>    Check if query has been researched"
    exit 1
    ;;
esac
