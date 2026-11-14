---
name: architecture-review
description: Independently challenge a proposed software architecture or feature design. Review boundaries, responsibilities, dependencies, data ownership, reliability, security, operability, and trade-offs. Use during project or feature planning, before implementation, when a meaningful design proposal exists.
---

# Architecture Review

## Objective

Find design risks, unnecessary complexity, unclear boundaries, and viable alternatives before implementation. Review the proposal against the actual requirements and repository evidence. Do not redesign for novelty.

## Inputs

Use the available planning document, requirements, constraints, architecture diagrams, and relevant repository evidence. For an existing project, inspect only the code paths and docs needed to validate claims. If evidence is missing, mark the review as limited rather than guessing.

## Review process

### 1. Restate the design

Briefly identify the problem, system boundary, main components, responsibilities, and important data/control flows. Note unclear or conflicting requirements.

### 2. Review boundaries and dependencies

Evaluate:
- Cohesion within modules and coupling between them.
- Dependency direction and cycles.
- Ownership of business rules and data.
- API/event contracts and integration boundaries.
- Whether a proposed service/module/aggregate has a clear responsibility.
- Whether the design fits existing conventions.

### 3. Review data and consistency

Evaluate data ownership, invariants, transaction boundaries, consistency expectations, concurrency, idempotency, migrations, and recovery. Flag distributed transactions or cross-context writes where relevant.

### 4. Review quality attributes

Evaluate only relevant:
- Security, authorization, privacy, and trust boundaries.
- Failure modes, retries, timeouts, circuit breaking, and graceful degradation.
- Performance assumptions and likely bottlenecks.
- Observability and operational support.
- Deployment, compatibility, migration, and rollback.
- Testability and maintainability.

### 5. Challenge complexity

Ask:
- What is the simplest design that satisfies the requirements?
- Which abstractions are justified by current needs?
- Is a pattern solving a real problem?
- Is a separate service, queue, database, or bounded context actually necessary?
- What assumptions would invalidate this design?

### 6. Produce findings

Prioritize findings:
- **Critical**: likely correctness, security, data-loss, or severe operational issue.
- **High**: substantial architectural risk or likely expensive rework.
- **Medium**: maintainability, coupling, or scalability concern with a plausible impact.
- **Low**: optional improvement or convention.

For each finding, include evidence, consequence, recommendation, and confidence. Distinguish confirmed issues from risks that require validation.

## Output format

# Architecture Review — <System/Feature>

## Review Scope and Evidence
What was reviewed, evidence inspected, and limitations.

## Architecture Understanding
Components, boundaries, responsibilities, and key flows.

## Findings
Priority | Evidence | Consequence | Recommendation | Confidence.

## Alternatives and Trade-offs
Only credible alternatives; explain cost and benefit.

## Overengineering Check
Unnecessary abstractions, components, or operational burden.

## Recommended Changes
Ordered changes, if any.

## Open Questions
Information required to reach a stronger conclusion.

## Verdict
One of:
- `Acceptable`: no material issue found in the reviewed scope.
- `Acceptable with changes`: proceed only after addressing specified findings.
- `Rework required`: core design issue needs a revised proposal.
- `Insufficient evidence`: cannot responsibly assess.

## Rules

- Do not implement code.
- Do not modify the source plan directly unless the user asks; return findings for the planning skill to integrate.
- Do not treat every theoretical scalability concern as a blocker.
- Do not claim formal compliance with a standard unless it was actually assessed.
- Be precise about uncertainty and evidence.
