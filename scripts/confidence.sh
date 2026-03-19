#!/bin/bash
# deep-research confidence scorer
# Usage: bash scripts/confidence.sh <sources.json> <plan.json>
#
# Outputs a confidence score 0-100 and a recommendation.
# Exit 0 = sufficient (≥80%), exit 1 = needs more research.

set -euo pipefail

SOURCES="${1:?Usage: confidence.sh <sources.json> <plan.json>}"
PLAN="${2:?}"

# Extract data with basic jq-like parsing (using grep/sed for portability)
if command -v jq &>/dev/null; then
  total_perspectives=$(jq -r '.perspectives | length' "$PLAN" 2>/dev/null || echo "0")
  total_sections=$(jq -r '.sections | length' "$PLAN" 2>/dev/null || echo "1")
  total_sources=$(jq -r 'length' "$SOURCES" 2>/dev/null || echo "0")
  high_quality=$(jq '[.[] | select(.quality >= 4)] | length' "$SOURCES" 2>/dev/null || echo "0")

  # Perspectives covered = perspectives with at least 1 source
  perspectives_covered=$(jq -r '[.[].perspective] | unique | length' "$SOURCES" 2>/dev/null || echo "0")

  # Sections with 3+ sources
  # (simplified: just check total source density)
  sections_covered=$(jq -r '
    if length >= total_sections * 3 then total_sections
    elif length >= total_sections then length
    else length
    end' "$SOURCES" <<< "{\"total_sections\": $total_sections}" 2>/dev/null || echo "0")
else
  # Fallback without jq — basic counting
  total_perspectives=$(grep -c '"id"' "$PLAN" 2>/dev/null || echo "1")
  total_sources=$(grep -c '"url"' "$SOURCES" 2>/dev/null || echo "0")
  high_quality=$(grep -c '"quality": [45]' "$SOURCES" 2>/dev/null || echo "0")
  perspectives_covered=$total_perspectives  # assume covered if sources exist
  sections_covered=$total_perspectives
fi

# Guard against division by zero
[ "$total_perspectives" -eq 0 ] && total_perspectives=1
[ "$total_sections" -eq 0 ] && total_sections=1
[ "$total_sources" -eq 0 ] && total_sources=1

# Confidence formula
perspective_score=$(( (perspectives_covered * 100) / total_perspectives ))
quality_score=$(( (high_quality * 100) / total_sources ))
section_score=$(( (sections_covered * 100) / total_sections ))

# Weighted: 40% perspectives, 30% quality, 30% sections
confidence=$(( (perspective_score * 40 + quality_score * 30 + section_score * 30) / 100 ))

# Clamp to 100
[ "$confidence" -gt 100 ] && confidence=100

echo "=== Confidence Score ==="
echo "Perspectives covered: $perspectives_covered/$total_perspectives (${perspective_score}%)"
echo "High-quality sources: $high_quality/$total_sources (${quality_score}%)"
echo "Sections with sources: $sections_covered/$total_sections (${section_score}%)"
echo ""
echo "Overall confidence: ${confidence}%"
echo ""

if [ "$confidence" -ge 80 ]; then
  echo "✅ RECOMMENDATION: Sufficient — proceed to synthesis"
  exit 0
elif [ "$confidence" -ge 50 ]; then
  echo "⚠️  RECOMMENDATION: Do one more depth round, focus on gaps"
  exit 1
else
  echo "❌ RECOMMENDATION: Insufficient coverage — widen breadth"
  exit 1
fi
