---
name: crap-score
disable-model-invocation: true
description: Identify changed Go and TypeScript functions that need higher test coverage or refactoring by calculating CRAP (Change Risk Anti-Patterns) score. Use when the user asks about CRAP score, Change Risk Anti-Patterns, complexity plus coverage, code areas needing tests, or methods needing refactoring.
argument-hint: [path, package, or PR base ref]
---

# CRAP score review

Use CRAP score to identify functions where insufficient tests and branching complexity combine into change risk.

```
CRAP(m) = CC(m)^2 × (1 - coverage(m))^3 + CC(m)
```

- `CC(m)` is cyclomatic complexity for function or method `m`.
- `coverage(m)` is a decimal from 0 to 1.
- A lower score is better.
- The default function threshold is `30`.
- Scope reporting to changed functions unless the user asks for a full baseline.

## Required delegation

Delegate every CRAP assessment to one read-only `scout` sub-agent before
reporting findings or proposing code changes. The sub-agent must own metric
collection and source inspection. The parent agent must retain the final
decision on remediation and present only evidence-backed findings.

Use this task contract:

```text
# Target
Assess CRAP score for [changed functions | supplied path | specified PR base].
Do not edit files.

# Change
1. Collect per-function cyclomatic complexity and coverage with the repository's
   supported Go and TypeScript tools.
2. Scope to functions overlapping the supplied diff where a base ref exists.
3. Calculate CRAP = CC^2 × (1 - coverage)^3 + CC for every matched function.
4. For every score above threshold, report file, declaration line, function,
   CC, coverage, CRAP, required coverage for CRAP <= 30 where possible, and
   the relevant uncovered branch classes from source.
5. Mark unmatched, generated, test-only, anonymous, or unsupported functions
   explicitly. Never invent coverage.

# Acceptance
Return a compact table ordered by CRAP descending plus raw command output or
structured-tool output that supports every number. Do not run formatters,
linters, or project-wide tests beyond coverage collection.
```

For Go-only and TypeScript-only scopes, use one sub-agent. For a combined
repository assessment, dispatch independent Go and TypeScript scouts in the
same `task` batch because the metric tools, coverage artifacts, and source
trees are independent. Do not let them edit shared files.

After the scout returns:

1. Verify its reported paths and method boundaries against the repository.
2. Apply the decision rules below to select "increase coverage" or "refactor".
3. If the user requests fixes, delegate separate implementation agents by
   non-overlapping function/file ownership. A coverage agent adds behavioral
   tests. A refactor agent simplifies production code and updates affected
   callers. Do not ask one agent to both score and approve its own fix.
4. Run the targeted changed-contract tests after implementation.

## Decision rules

Do not report a CRAP number alone. Every finding must state the function's complexity, coverage, score, and the correct remediation.

| Condition | Recommendation |
|---|---|
| `CC > 30` | Refactor. Full coverage cannot reduce CRAP below 30. |
| `CRAP > 30`, `CC <= 30` | Add tests until coverage reaches the calculated minimum. |
| `CC` is 10–19 and coverage is below 50% | Increase focused branch coverage. Coverage is the main risk. |
| `CC` is 20–30 and coverage is below its score-30 minimum | Increase coverage now. Also consider splitting the function if branch tests are hard to write. |
| `CC > 15`, coverage is at least 70%, and CRAP remains high | Refactor. The function has substantial tested branching and remains difficult to change. |
| `CC > 30` and coverage is low | Refactor first, then add branch-focused tests. Do not attempt to test your way out of unmaintainable complexity. |

For a score threshold `T` where `CC < T`, calculate required coverage as:

```
required_coverage = 1 - ((T - CC) / CC^2)^(1/3)
```

Round this upward to a whole percentage. If `CC >= T`, required coverage is not applicable because testing cannot pass the threshold.

Canonical CRAP threshold guidance for `T = 30`:

| Cyclomatic complexity | Approximate coverage needed for CRAP <= 30 |
|---:|---:|
| 0–5 | 0% |
| 10 | 42% |
| 15 | 57% |
| 20 | 71% |
| 25 | 80% |
| 30 | 100% |
| 31+ | Refactor required |

Do not demand arbitrary coverage percentages where the formula gives a lower, sufficient number. Focus tests on decision branches and error paths, not lines that execute incidentally.

## Scope changed code

For a pull request or branch review, find changed line ranges first:

```bash
git diff --unified=0 origin/main...HEAD
```

Only report a function when its source range overlaps an added or modified line range. Include a function newly introduced in the diff even when its body has no executable coverage yet.

Do not score tests, generated code, vendored code, snapshots, or build output. Do not report unchanged legacy functions unless the user asks for a baseline.

## Go workflow

Prefer [`padiazg/go-crap`](https://github.com/padiazg/go-crap) for direct CRAP analysis:

```bash
go-crap scan ./apps/api/... --threshold 30 --format github
```

Use its JSON or SARIF output when a structured report is needed:

```bash
go-crap scan ./apps/api/... --threshold 30 --format json
```

Use `--fail-above` only when the user asks for a hard gate. Use a baseline file before introducing a hard gate on an existing codebase.

If `go-crap` is unavailable, combine the standard sources:

```bash
cd apps/api
go test -coverprofile=coverage.out ./...
go tool cover -func=coverage.out
gocyclo -format json .
```

`go tool cover -func` emits function coverage in this form:

```text
path/file.go:42: FunctionName 71.4%
```

Join coverage and complexity by normalized file path, declaration start line, and function name. Treat unmatched functions as a reporting limitation, not as fabricated zero coverage. Flag these separately:

- anonymous functions
- generic methods whose renderings differ by tool
- generated or test-only functions
- functions excluded from Go coverage instrumentation

For Go diff-only coverage context, [`vearutop/gocovdiff`](https://github.com/vearutop/gocovdiff) is useful evidence for filtering coverage by changed lines. It does not itself compute CRAP score.

## TypeScript workflow

Prefer [`breezy-bays-labs/crap4ts`](https://github.com/breezy-bays-labs/crap4ts) for direct CRAP analysis:

```bash
pnpm exec crap4ts \
  --src apps/web/src \
  --coverage-path apps/web/coverage/coverage-final.json \
  --threshold 30 \
  --diff main \
  --format markdown \
  --breakdown exceeding
```

Run Vitest coverage first. Use the app's existing test command and coverage settings. If coverage reporting is not configured, add it only after confirming the repository's Vitest/Istanbul provider convention.

Istanbul JSON coverage stores function metadata in `fnMap` and hit counts in `f`. Join AST-declared functions to those entries by source file and source range. Treat unmatched arrow callbacks and transformed source mappings as a limitation; do not silently assign a score.

Run each application separately. Do not mix `apps/web` and `apps/admin` coverage data.

## Reporting format

Order findings by CRAP score descending. Use this exact style:

```text
CRAP 46.8 — apps/api/internal/pipeline/reconcile.go:91 — reconcileTasks
CC 14, coverage 18%. Increase branch coverage to at least 54% for CRAP <= 30.
Test duplicate-rule reconciliation, existing-task update, soft-deleted replacement, and database-error paths.
```

```text
CRAP 34.0 — apps/web/src/lib/rules.ts:52 — resolveRule
CC 34, coverage 100%. Refactor required: full coverage cannot reduce CRAP below 34.
Extract rule parsing, normalization, and fallback selection into separate functions.
```

For each "increase coverage" finding, name uncovered decision classes from the function body. For each "refactor" finding, propose a concrete decomposition boundary. Never prescribe superficial extraction just to lower a metric.

Summarize with:

- changed functions analyzed
- functions above threshold
- functions requiring tests
- functions requiring refactoring
- unmatched or excluded functions
- whether the check is advisory or gating

## GitHub Actions integration

Default to an advisory check. It must notify authors without blocking a pull request.

Emit inline annotations for each finding:

```text
::warning file=apps/api/internal/pipeline/reconcile.go,line=91,endLine=142,title=CRAP 46.8 — increase coverage::CC 14, coverage 18%. Raise coverage to at least 54% for CRAP <= 30.
```

For refactoring:

```text
::warning file=apps/web/src/lib/rules.ts,line=52,endLine=109,title=CRAP 34 — refactor required::CC 34. Full coverage cannot reduce CRAP below 34; split decision branches into smaller functions.
```

Use a sticky PR summary comment for findings that need more detail. [`marocchino/sticky-pull-request-comment`](https://github.com/marocchino/sticky-pull-request-comment) needs `pull-requests: write` permission.

Soft-fail pattern:

- Run the scorer and preserve its output.
- Emit warnings and update the sticky comment.
- Exit `0` after reporting findings.
- Upload JSON/SARIF/Markdown report artifacts.

Hard-gate pattern, only after an agreed baseline:

- Fail only for newly changed functions above threshold.
- Preserve known legacy findings in a baseline.
- Exit nonzero after reporting violations.

Do not turn a first CRAP rollout into a whole-repository hard gate.

## Sources

- [CRAP4J FAQ and threshold guidance](https://www.crap4j.org/faq.html)
- [go-crap](https://github.com/padiazg/go-crap)
- [crap4ts](https://github.com/breezy-bays-labs/crap4ts)
- [Go coverage tool documentation](https://pkg.go.dev/cmd/cover)
- [gocyclo](https://github.com/fzipp/gocyclo)
- [gocovdiff](https://github.com/vearutop/gocovdiff)
- [GitHub workflow command annotations](https://docs.github.com/actions/using-workflows/workflow-commands-for-github-actions)
- [Sticky pull request comments](https://github.com/marocchino/sticky-pull-request-comment)
