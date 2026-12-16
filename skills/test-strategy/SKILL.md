---
name: test-strategy
description: Design a risk-based testing strategy for a project or feature. Map requirements and acceptance criteria to unit, integration, feature/API, acceptance, regression, and non-functional tests, including test data and dependency boundaries. Use during planning before implementation.
---

# Test Strategy

## Objective

Define how the system's required behavior will be verified. Choose test levels based on risk and boundaries, not a fixed coverage quota.

## Inputs

Use requirements, acceptance criteria, architecture/module boundaries, data model, integration contracts, and repository testing conventions. For an existing project, inspect relevant test configuration and nearby tests. Do not assume a framework or test command.

If requirements are vague, identify the missing acceptance criteria before proposing detailed test cases.

## Process

### 1. Identify critical behavior

Extract:
- Business rules and invariants.
- User-visible scenarios and acceptance criteria.
- Authorization and validation rules.
- Persistence and consistency guarantees.
- API/event contracts.
- External dependencies and asynchronous behavior.
- Failure, retry, concurrency, and recovery behavior.

Prioritize by business impact, likelihood of regression, and failure cost.

### 2. Choose test levels

Use the smallest test boundary that gives trustworthy evidence:

- **Unit**: pure/domain logic and isolated application behavior.
- **Integration**: real interaction between components such as database, queue, cache, filesystem, or adapter.
- **Feature/API**: end-to-end application behavior through the framework boundary, including routing, middleware, validation, and authorization.
- **Acceptance/system**: user or business outcome across multiple components where the risk justifies it.
- **Contract**: compatibility between services or producers/consumers where contracts matter.
- **Non-functional**: performance, security, resilience, accessibility, or operational behavior when relevant.
- **Browser E2E (web UI projects)**: a project has a web UI when it serves HTML to a browser (signals: a frontend framework or dev server in `package.json`, server-rendered templates, or an existing `playwright.config.*`). Use `@playwright/test` ≥ 1.59, only for acceptance criteria observable only in the browser (layout, navigation, client-side state), run by the literal `./tests/e2e.sh`, with stable selectors (role/label/test id) and deterministic data. Logic stays at unit/API level.

Do not label tests solely by filename or framework convention; describe what boundary they exercise.

### 3. Map requirements to tests

Create a traceability table:

| Requirement / Acceptance Criterion | Risk | Test Level | Scenario | Expected Evidence |
|---|---|---|---|---|

Include:
- Happy path.
- Invalid and missing input.
- Boundary values.
- Unauthorized/forbidden access.
- Not-found and conflict cases.
- Persistence and transaction behavior.
- External dependency failure and timeout.
- Duplicate/retry/idempotency behavior.
- Concurrency/race conditions where relevant.
- Regression scenarios.

Avoid redundant tests that prove the same behavior at expensive layers without added confidence.

### 4. Define test data and isolation

Specify:
- Fixtures/factories/builders and representative data.
- Database reset/transaction strategy.
- Mock/fake/stub boundaries and why.
- Which dependencies should be real in integration tests.
- Determinism, time, randomness, and external service control.
- Cleanup and test independence.

Prefer testing observable behavior over private implementation details.

### 5. Define quality gates

Recommend commands and CI gates only when supported by repository evidence or an explicit proposed stack. Consider lint/static analysis, unit/integration suites, migrations, contract checks, and targeted performance/security checks.

Do not invent commands. Mark proposed commands as unverified until run.

### 6. Review testability

Identify design constraints that make behavior difficult to test: hidden side effects, global state, time coupling, hard-coded dependencies, unclear ownership, or overly broad interfaces. Recommend the smallest design seam that improves testability without distorting the architecture.

## Output format

# Test Strategy — <Project/Feature>

## Scope and Risk Priorities
What behavior is in scope and what failures matter most.

## Test-Level Allocation
What belongs in unit, integration, feature/API, acceptance, contract, and non-functional testing, with rationale.

## Requirement-to-Test Matrix
Trace each acceptance criterion to concrete scenarios and expected evidence.

## Test Data and Isolation
Fixtures, factories, fakes/mocks, real dependencies, reset/cleanup, determinism.

## Regression Strategy
Existing behavior and high-risk paths that must remain correct.

## CI / Quality Gates
Verified existing commands and proposed gates, clearly distinguished.

## Testability Risks
Design issues and minimal recommendations.

## Coverage Gaps / Open Questions
Unspecified behavior or risks not yet testable.

## Rules

- Do not implement tests or application code unless separately authorized.
- Do not promise complete coverage or equate a percentage with correctness.
- Do not invent framework commands, test files, or existing tests.
- Map tests to requirements and risks; avoid arbitrary test counts.
- Return the strategy to the planning skill for integration into the plan.
