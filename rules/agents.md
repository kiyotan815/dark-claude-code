# Agent Orchestration

## Immediate Agent Usage

No user prompt needed:
1. Code just written/modified - Use **dcc:code-reviewer**
2. Security-sensitive diff - escalate to **dcc:security-reviewer**
3. Design doc ready for Codex - **dcc:spec-reviewer** before delegating,
   **dcc:codex-auditor** after implementation

## Parallel Task Execution

ALWAYS launch independent agents in one message so they run concurrently.
For large fan-out work (codebase-wide audits, 10+ independent items) prefer
the Workflow tool when the user has opted in (`ultracode` / "use a workflow").

## Multi-Perspective Analysis

For complex tasks, enter Plan Mode, write the plan, and run critique rounds
with split role sub-agents (general-purpose with distinct briefs) before
implementing:
- Factual reviewer
- Senior engineer
- Security expert
- Consistency reviewer
- Redundancy checker
