---
name: prototype
disable-model-invocation: true
description: Rapidly build a throwaway prototype from a plain-English description, then iterate on it with the user via follow-up questions. Use when the user wants a quick prototype, mockup, proof of concept, or to try out an idea.
argument-hint: [--mode html|cli] <description>
---

# Prototype

Build the smallest thing that demonstrates the idea, verify it runs, show the user, then iterate.

**Prototype code is disposable — the prototype file is not.** Keep the file (Step 5); just don't hold its code to production standards. Optimize for speed of learning. Skip tests, skip error handling for impossible cases, skip abstractions. Do NOT gold-plate the first pass.

## Scope

**One file. Hard limit.** If the idea cannot fit in a single `.html` or a single script, do not split it into modules — say so, name what is making it too big, and ask the user which part of the idea to cut.

Out of scope unless the user explicitly asks:

- **Auth, login, sessions, users** — assume a single anonymous user.
- **Accessibility polish** — no ARIA, no focus management, no keyboard nav beyond what plain HTML gives for free.
- **Error, empty, and loading states** — happy path only. No spinners, no error banners, no empty-state art.

In scope:

- **Responsive layout** (html) — prototypes should hold up at mobile widths, not just one desktop viewport.
- **`--help` output** (cli) — the one piece of interface polish worth doing, because it is how the user rediscovers the prototype next week.
- **Persistence, if the idea is about persistence** — in-memory by default, but reach for `localStorage`, a temp file, or sqlite when that is the thing being prototyped. Still one file.

**Data is always hardcoded fixtures.** Inline it in the file. No `fetch`, no API keys, no network — the prototype must run offline and never break from a rate limit or an expired token. If the integration itself is the point, say that a prototype can't demonstrate it and ask what to fake.

## Where things go

**Every artifact lives under `~/prototypes/<topic>/`.** Pick a short kebab-case `<topic>` from the description (`~/prototypes/kanban-board/`, `~/prototypes/log-tailer/`). Not the scratchpad — these are meant to survive the session.

The one-file limit applies to the prototype itself. The directory also holds the browser screenshots and, once the idea graduates, `LEARNINGS.md` (Step 6).

## Step 1: Parse args

Parse `--mode html|cli` off the front of the args. Default is `html`. Everything else is the description.

## Step 2: Build

### Mode: html

Produce a SINGLE self-contained `.html` file — no build step, no npm, no bundler.

- Preact + htm via ESM CDN imports in a `<script type="module">`, pinned versions:
  ```js
  import { render } from 'https://esm.sh/preact@10'
  import { useState } from 'https://esm.sh/preact@10/hooks'
  import { html } from 'https://esm.sh/htm@3/preact'
  ```
- **htm is not JSX.** Every expression needs `${}`, including attributes: `onClick=${fn}`. Component tags interpolate the component: `<${Counter} />`. Closing tags are `<//>`. Preact accepts `class` directly.
- Plain CSS in a `<style>` block. No Tailwind CDN, no external stylesheets, no remote images or fonts — keep it offline-capable and paste-portable.
- Load the `anti-slop` skill before styling so the UI doesn't look like generic AI output.
- Write to `~/prototypes/<topic>/index.html` unless the user named a path.

### Mode: cli

Produce a SINGLE executable script — never a venv, a `requirements.txt`, or a `pip install`.

- Default **Python 3, stdlib only**. Use bash only when the task is genuinely shell-shaped (orchestrating existing binaries, file plumbing) — state which you picked and why in one line.
- Write to `~/prototypes/<topic>/` with a descriptive filename.
- **If and only if the prototype needs third-party deps, use `uv` with an inline PEP 723 script header.** Never `pip install`, never a venv — the deps are declared in the file and `uv` resolves them at run time, so it stays one self-contained artifact:
  ```python
  #!/usr/bin/env -S uv run --script
  # /// script
  # requires-python = ">=3.11"
  # dependencies = ["rich", "textual"]
  # ///
  ```
  Run it as `./thing.py` or `uv run ./thing.py`. Keep the dep list to what the idea actually needs — a prototype pulling five libraries is a signal the scope is too big.
- No deps needed? Plain `#!/usr/bin/env python3` and stdlib. Don't reach for `uv` reflexively.
- `chmod +x` either way, so it runs as `./thing.py` without an interpreter prefix.
- **Parse args with `argparse`** (or `click` if you already took a uv dep on it) — even for one flag. It gives `--help` free, and `--help` is the prototype's entire interface documentation.
- **stdout is the product.** Print plain readable text; on stdlib, pad tables with f-strings rather than inventing a formatter. Skip progress bars and spinners regardless — they prove nothing about the idea.
- **Interactive prototypes are allowed** — prompts, menus, REPL loops, even a `rich`/`textual` TUI if the interaction *is* the idea. See Step 3 for how to verify one without blocking forever.
- Diagnostics go to **stderr**, results to **stdout**, so the prototype stays pipeable.
- Read **stdin** when the idea is pipe-shaped (`cat x | ./thing.py`); otherwise take a path or literal argument.
- Fixture data goes in a module-level `dict`/`list` at the top of the file where it is obvious and editable.
- Exit `0` on success, non-zero on failure. That is the whole error-handling budget — no retries, no custom exception classes, and let real tracebacks surface rather than swallowing them.

## Step 3: Verify and show

**html — the `browser` skill is mandatory, every single round.** Never show the user a prototype you have not actually loaded. Invoke `browser`, then:

1. Open the file and **read the console**. An htm/ESM typo fails silently to a blank page — a screenshot alone will not tell you why. Fix console errors before reporting anything.
2. **Drive the interactions**, don't just look at them. Click the buttons, type in the inputs, submit the form. A prototype exists to prove an interaction works; a static screenshot proves only that it painted.
3. Screenshot the meaningful states — at minimum the initial view and the view after the primary interaction.
4. Check one narrow viewport, since responsive is in scope.
5. Report what you exercised and what you saw. If something is broken and you cannot fix it, say so plainly instead of showing a screenshot that hides it.

**cli — run it for real and paste real output.** Never hand-write, summarize, or predict what the script would print; if output is not copied from an actual run, it does not count as verification.

- **Choose the runs that prove the idea**, and say which you chose and why. There is no fixed checklist — a parser prototype earns a tricky-input run, a formatter earns a wide-output run. If you skipped an obvious case, name it rather than letting it look covered.
- **Non-interactive scripts**: invoke directly with representative args. Feed scripted stdin where the idea is pipe-shaped (`printf 'a\nb\n' | ./thing.py`).
- **Interactive scripts** (prompts, menus, REPL, TUI): use the `tmux` skill. Launch it in a window, send keys, read the pane back. Do NOT run a blocking interactive script in the foreground — it will hang the turn waiting on input that never comes.
- **uv scripts**: the first run resolves dependencies and may be slow or fail on a bad dep pin. Confirm it actually launched rather than reporting a resolution error as a working prototype.
- Non-zero exit or a traceback means it is broken. Fix it, or say plainly that it is broken — never present a failed run as a success.

Re-run this whole check after **every** edit in Step 4. Iterating without re-verifying is how a working demo silently becomes a blank page or a traceback.

## Step 4: Iterate

Ask follow-up questions to sharpen the idea using AskUserQuestion: 1-3 questions, concrete options, about genuine forks in the design (what's the core interaction? what's missing? which direction next?). Not "is this good?"

Apply the answers, re-verify (Step 3), ask again. Loop until the user is satisfied or says stop.

Edit the **same file** each round. Never write `-v2` / `-final` variants.

## Step 5: Keep it

**Always keep the prototype.** A single self-contained file costs nothing to hold onto and stays runnable forever — it is the living record of what was tried. Never delete it; it already lives in `~/prototypes/<topic>/`, so there is nothing to rescue from a temp directory.

For a cli prototype that turns out to be genuinely useful day to day, offer to symlink it into `~/.local/bin` so it is invocable by name from anywhere. Offer — don't do it unprompted.

## Step 6: Offer the handoff

**When the loop converges — the user stops asking for changes, or says "that's it" / "ship it" / "let's build it" — proactively offer to graduate the idea.** Don't wait to be asked, and don't offer after every round; only once the shape of the thing is actually settled.

Offer it as three concrete steps, and confirm before starting:

1. **Write the learnings** to `~/prototypes/<topic>/LEARNINGS.md` — what the prototype proved, the design decisions and *why*, the interactions that worked, the dead ends tried, and the gotchas hit. This is the durable output; the code was just how you found it out.
2. **Run `/prd`** to turn the settled idea into a proper requirements doc. Feed it the description, the `LEARNINGS.md`, and the prototype path — it plans against a validated idea instead of a guess, which is the whole point of having prototyped first.
3. **Run `/handoff`** so a fresh agent implements it for real in its own worktree.

Two things to get right before invoking `/handoff`:

- **Ask which repo the real implementation belongs in.** `~/prototypes/<topic>/` is not a git repo and `/handoff` needs a worktree — the prototype is the reference, not the target.
- **The handoff prompt must stand alone.** The new agent sees none of this conversation, so inline the PRD and the key learnings into the brief, and point at the prototype file by absolute path as the behavioral reference.

**Carry over the learnings, not the code.** Say this explicitly in the brief: the prototype keeps its shortcuts (no auth, no error or empty states, fixture data instead of real sources, one file) and is a spec to read, not a codebase to extend. Whoever picks it up should build fresh.

If the user would rather build it themselves, stop after the `LEARNINGS.md` and PRD — the write-up is worth having either way.
