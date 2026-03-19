# deep-research-v2

Long-running research skill for OpenClaw. Supports hours/days sessions with state checkpointing, perspective diversification, idempotent steps, and resume detection.

## Phase A — File-Based

- ✅ State checkpointing (`state.json` per phase)
- ✅ Perspective diversification (3-5 lenses)
- ✅ Idempotent step execution
- ✅ Resume detection (`research/active/`)
- ✅ Progressive synthesis (section-by-section to `draft/`)
- ✅ Confidence-based termination
- ✅ Discord progress updates

## Installation

```bash
cp -r SKILL.md scripts/ ~/.openclaw/skills/deep-research-v2/
```

## Usage

Trigger: "research [topic]" or "deep research [topic]"
