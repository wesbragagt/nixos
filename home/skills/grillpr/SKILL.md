---
name: grillpr
disable-model-invocation: true
description: "Grill a pull request until the review, the code, and the PR description agree. Splits the diff across adversarial reviewers, verifies every finding against the repository, then resolves each open assumption with the user, one question at a time. Use when the user types /grillpr, or asks to grill, challenge, stress-test, or harden a pull request. Do not use it to implement a feature."
---

# grillpr

## 1. Read the PR before you split it

Resolve the target first. With no PR number, use the current branch's PR. If the
branch has no PR, stop and ask the user for a target.

```bash
gh pr view <n> --json body,isDraft,headRefOid,baseRefName \
  -q '.isDraft, .headRefOid, .baseRefName, .body'
git diff origin/<baseRefName>...HEAD --stat
```

Find the PR's own stated policy — the invariant it claims to hold ("the old
store is untouched", "the new write never blocks the caller", "reads do not
change"). That policy is the weapon. Every reviewer gets it, and every finding is
measured against it.

If the body states no invariant, read the diff and infer one. Show it to the
user with `AskUserQuestion` and get confirmation before you launch any agent.

Read the body for self-contradiction first. A body that says "seven tables" and
then lists eleven is a finding you get for free, before any agent starts.

## 2. Split by path, not by concern

The `/grillpr` invocation authorizes the fan-out. Do not ask for approval to
launch the agents.

Group the diff into 3 to 5 sets of files that do not overlap. One agent per set,
all launched in a single message so they run at once. Overlapping sets waste
tokens and produce duplicate findings you then have to reconcile.

A grouping that works for most PRs:

- one `code-reviewer` agent per subsystem touched (2 to 3 agents);
- one `code-reviewer` agent for the schema surface — migrations, ORM schema,
  generated types;
- one `general-purpose` agent for the PR body and the docs, auditing every
  factual claim against the code.

`code-reviewer` cannot run `gh`. Paste the PR body text into its prompt.

Give each agent: the repo path, the branch, the exact file list, the PR's stated
policy verbatim, and a numbered list of attacks. Require file:line evidence,
a must-fix / should-fix / optional rank, and an explicit "No findings" for
anything the repository does not support. Tell them not to edit files.

## 3. Verify every finding yourself

Do not pass agent output to the user. Agents report confident errors.

1. Open each cited file:line and confirm the code says what the finding claims.
2. Drop any finding you cannot reproduce from the repository. Say it was dropped.
3. Merge duplicates that different agents found at the same line.
4. Re-rank against the stated policy. A finding that breaks the policy is
   must-fix, whatever the agent called it.

Rank the survivors: must-fix, should-fix, optional. Cap the list at 5 per rank.

## 4. Grill the user, one question at a time

Every finding that depends on intent, not on code, becomes a question. Do not
guess the intent.

1. Ask the highest-risk open question with one `AskUserQuestion` call. Give 2 to
   4 ranked options.
2. Wait for the answer. Never send two questions in one call.
3. Fold the answer into the finding list — it can promote, demote, or delete
   findings.
4. Repeat until no open assumption is left.

If the codebase can answer the question, read the codebase instead of asking.

## 5. Report

State, in this order:

1. must-fix findings, each with file:line and the policy it breaks;
2. should-fix and optional findings;
3. claims in the PR body that the code does not support;
4. findings you dropped, and why;
5. one concrete next action.

Do not edit code, and do not post PR comments, unless the user asks.
