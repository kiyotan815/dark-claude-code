# Testing Requirements

## Minimum Test Coverage: 80%

Test types (unit and integration always; E2E where the repo has a suite):
1. **Unit** - functions, utilities, components
2. **Integration** - API endpoints, database operations
3. **E2E** - critical user flows, only in repos that already have an E2E
   suite (see below)

TDD is mandatory — the workflow is defined in the global CLAUDE.md
(RED → GREEN → REFACTOR); the `dcc:tdd-workflow` skill has the details.

## E2E in repos that have a suite

A repo has an E2E suite when it has a Playwright (or equivalent) config and
at least one test file under that config's test directory. If it also has
a guide (e.g. `docs/e2e.md`), follow it. In those repos:

- A change that alters a user-visible flow (routes, steps, form fields, or
  the role names, labels, and test ids the suite selects on) updates the
  affected E2E tests in the same PR. Fix existing scenarios first; add a
  new one only when the repo's guide lists the flow as critical or the
  user asks, otherwise name the uncovered flow in the PR.
- Follow the repo's guide for selectors, read-only limits, device lists,
  and cost. Never add a test that spends money or writes data without the
  user's approval.
- If the suite only runs against a deployed environment, the RED step does
  not apply to the E2E tests and they cannot be seen passing before merge
  (unit and integration tests still go RED first). Do not merge or deploy
  to get a result. Run the suite against a deployed environment only as
  the repo's guide allows (no guide: ask first); a pre-merge failure there
  reflects the old deployment, so do not change the test to make it pass.
  State in the PR which E2E tests are unverified until the post-merge run;
  if the session is still open after the merge, check that run and report
  it.
- Do not introduce an E2E suite in a repo that has none unless asked.

## Troubleshooting Test Failures

1. Check test isolation and mocks
2. Fix the implementation, not the tests (unless the test is wrong)
