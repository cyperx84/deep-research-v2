# deep-research

Long-running deep research skill for OpenClaw. Supports hours/days sessions with state checkpointing, perspective diversification, idempotent steps, and crash recovery. Backwards compatible with v1.

## Trigger

Use when the user says any of:
- "research [topic]"
- "deep research [topic]"
- "do a deep dive on [topic]"
- "investigate [topic]"
- "find out everything about [topic]"
- Any `RESEARCH_DISPATCH:` structured message

## Parameters

- `--breadth N` — parallel search queries per iteration (default: 4, max: 8)
- `--depth N` — recursive depth levels (default: 2, max: 4)
- `--output vault` — write result to Obsidian vault (default: true)
- `--output discord` — post summary to Discord (default: true)
- `--perspectives N` — number of research lenses to generate (default: 4, range: 3-5)

---

## Execution Flow

### Step 0 — Resume Check

Before starting anything, check for incomplete research:

1. Run: `bash ~/.openclaw/skills/deep-research/scripts/phase-check.sh active`
2. If it returns an active state file path:
   - Read the `state.json`
   - Report to user: "Found incomplete research: **{query}**. Last phase: **{phase}** ({progress}). Resume?"
   - On approval: skip to the phase after the last completed one
   - On decline: archive the old state to `research/completed/` and start fresh
3. If no active state: proceed to Step 1

### Step 1 — Initialize

Generate a slug from the query (lowercase, hyphens, max 50 chars). Create directory structure:

```
research/active/{slug}/
├── state.json
├── plan.json
├── sources.json
├── draft/
│   ├── 01-{section}.md
│   ├── 02-{section}.md
│   └── ...
└── report.md (created in Phase 5)
```

Write initial `state.json`:
```json
{
  "query": "{original query}",
  "slug": "{slug}",
  "phase": "plan",
  "breadth": {breadth},
  "depth": {depth},
  "perspectives": {perspectives},
  "phases": {
    "plan": { "status": "pending" },
    "breadth": { "status": "pending" },
    "depth": { "status": "pending" },
    "synthesis": { "status": "pending" },
    "report": { "status": "pending" }
  },
  "sources": { "total": 0, "highQuality": 0 },
  "tokenUsage": { "total": 0, "budget": 500000 },
  "createdAt": "{ISO timestamp}",
  "updatedAt": "{ISO timestamp}"
}
```

### Step 2 — Plan Phase (with Perspective Diversification)

**Model:** Main model (needs reasoning).

1. Generate {perspectives} diverse research lenses for the query. Each lens should cover a fundamentally different angle. Examples:
   - Technical (architecture, implementation, benchmarks)
   - Market (products, pricing, adoption, competitors)
   - Legal/ethical (regulation, compliance, risks)
   - User experience (quality, accessibility, friction)
   - Historical (timeline, evolution, precedents)
   - Scientific (papers, research, evidence)

2. For each perspective, generate 2-3 specific search queries. Total queries = breadth.

3. Write `plan.json`:
```json
{
  "query": "{original query}",
  "perspectives": [
    {
      "id": "technical",
      "name": "Technical Architecture",
      "description": "How it works internally, key components, performance",
      "queries": ["{query 1}", "{query 2}"]
    }
  ],
  "sections": [
    { "id": "01-overview", "title": "Overview", "perspective": null },
    { "id": "02-technical", "title": "Technical Analysis", "perspective": "technical" }
  ]
}
```

4. Write skeleton sections to `draft/` — one paragraph each describing what the section will cover.

5. Update `state.json`: phase = "breadth", phases.plan.status = "complete"
6. Post Discord update: `📋 Research plan ready — {topic} · {N} perspectives · {N} queries`

### Step 3 — Breadth Phase (Parallel Workers)

**Model:** Cheap model (GLM-5 or or-mini) for workers.

1. For each query from `plan.json`, spawn a Worker sub-agent in parallel:

```
sessions_spawn({
  model: "GLM",
  task: `Search and extract for research: "{query}"
Perspective: {perspective_name} — {perspective_description}

Steps:
1. web_search("{query}", count=10)
2. Pick the 3-5 most relevant results
3. web_fetch each URL, extract key facts/numbers/names/dates
4. Assess source quality (1-5): authority, recency, specificity, corroboration
5. Write findings to: research/active/{slug}/sources.json (APPEND mode)

Output format (JSON array entry):
{
  "query": "{query}",
  "perspective": "{perspective_id}",
  "url": "{url}",
  "title": "{page title}",
  "quality": 4,
  "facts": ["specific fact with source context", "..."],
  "nextDirections": [{"goal": "...", "rationale": "...", "priority": 8}]
}

IMPORTANT: Append to sources.json, don't overwrite. If the file exists, read it first, add your entries, write back the merged array.`,
  mode: "run"
})
```

2. After all workers complete, read merged `sources.json`.
3. Deduplicate learnings by similarity (same fact from different sources → keep highest quality).
4. Update `state.json`: sources counts, phase = "depth", phases.breadth.status = "complete"
5. Run confidence check: `bash scripts/confidence.sh research/active/{slug}/sources.json research/active/{slug}/plan.json`
6. Post Discord update: `🔍 Breadth complete — {N} sources from {N} perspectives · confidence: {score}%`

### Step 4 — Depth Phase (Targeted Deepening)

**Model:** Cheap model for workers.

1. Run confidence check. If confidence ≥ 80%: skip to synthesis.
2. Otherwise, identify gaps:
   - Which perspectives have < 3 high-quality sources?
   - Which `nextDirections` have highest priority?
   - What questions remain unanswered?

3. Generate depth queries (breadth/2 queries, focused on gaps).
4. Spawn workers (same template as breadth) for each depth query.
5. After workers complete, merge into `sources.json` (deduplicate).
6. Re-run confidence check.
7. Repeat depth rounds until confidence ≥ 80% OR max depth rounds reached.
8. Update `state.json`: phases.depth.status = "complete"
9. Post Discord update: `🔎 Depth complete — {total} sources · confidence: {score}%`

### Step 5 — Synthesis Phase (Progressive)

**Model:** Main model (needs reasoning for synthesis).

1. Read `sources.json` and `plan.json`.
2. For each section in the plan, expand the skeleton in `draft/`:
   - Read only the sources relevant to that section's perspective
   - Write 200-500 words with cited facts
   - Checkpoint after each section (update state.json with completed section IDs)
3. Update `state.json`: phases.synthesis.status = "complete"
4. Post Discord update: `✏️ Synthesis complete — {N} sections drafted`

### Step 6 — Report Assembly

1. Read all `draft/*.md` sections.
2. Assemble into `report.md` with this structure:
   ```markdown
   # {query}

   > Research completed: {date} · {total_sources} sources · {perspectives_count} perspectives

   ## Executive Summary
   {2-3 paragraph overview}

   ## Key Findings

   ### {Section 1 Title}
   {content with inline citations [source]}

   ### {Section 2 Title}
   {content}

   ## Gaps & Open Questions
   {what we couldn't find}

   ## Sources
   {numbered list of all URLs with quality scores}
   ```
3. Update `state.json`: phase = "report", phases.report.status = "complete", completedAt = now
4. Move `state.json` to `research/completed/{slug}.json`
5. If `--output vault`: run `node scripts/vault-write.mjs research/active/{slug}/report.md`
6. Post Discord completion: `✅ Research complete — [{query}] · {sources} sources · {sections} sections`
7. Clean up `research/workers/` files

---

## Confidence Scoring

Run via `scripts/confidence.sh`. Heuristic:

```
confidence = (perspectives_covered / total_perspectives) × 40
           + (sources_with_quality_4plus / total_sources) × 30
           + (sections_with_3plus_sources / total_sections) × 30
```

- ≥ 80%: sufficient, proceed to synthesis
- 50-79%: do one more depth round
- < 50%: widen breadth (add queries to undercovered perspectives)

## Idempotent Steps

Before executing any phase, check if output already exists:
- Plan: `plan.json` exists with content? Skip.
- Breadth: `sources.json` has entries for all plan queries? Skip completed queries only.
- Depth: confidence already ≥ 80%? Skip.
- Synthesis: `draft/01-*.md` exists? Skip that section.
- Report: `report.md` exists? Skip.

Use `scripts/phase-check.sh` to test.

## Fleet Integration

Any agent can dispatch research:

```
RESEARCH_DISPATCH:
query: "what is the best vector DB for local embeddings"
breadth: 4
depth: 2
notify_channel: #general
requestedBy: claw
```

On receiving `RESEARCH_DISPATCH:`:
1. Parse structured fields
2. Run full research flow
3. Post results to `notify_channel` when done
4. Credit `requestedBy` in completion message

## Model Strategy

| Phase | Model | Why |
|-------|-------|-----|
| Plan | Main model | Needs reasoning for perspective generation |
| Breadth workers | GLM-5 or or-mini | High volume search + extract |
| Depth workers | GLM-5 or or-mini | Same as breadth |
| Synthesis | Main model | Needs reasoning for writing |
| Report assembly | Any | Template assembly |

Override in sessions_spawn: `model: "GLM"`

## File Layout

```
research/
  active/{slug}/     ← current research state
  workers/           ← worker temp files (cleaned after merge)
  reports/           ← final assembled reports
  completed/{slug}.json  ← archived state files
```
