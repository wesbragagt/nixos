---
name: learn
disable-model-invocation: true
description: Learn a topic. Default mode builds a 20-hour plan of 10 two-hour sessions focused on the 20% that drives 80% of results. Teach mode runs a Feynman loop where the user re-explains the topic until they can explain it on their own.
argument-hint: "[teach] <topic>"
---

# Learn

Pick the mode from the arguments:

- `teach <topic>`: run the Feynman loop in "Teach mode".
- `<topic>`: build the 20-hour plan in "Plan mode".

## Plan mode

Build a 20-hour plan to learn a topic fast, focused on the 20% that drives 80% of results. Output 10 two-hour sessions, each ending with a 15-minute review.

### Step 1: Clarify the topic (if needed)

If the topic is ambiguous (e.g., "ML" → supervised? deep learning? deployment?), ask **one** clarifying question before proceeding. Otherwise skip.

### Step 2: Research the 20%

Delegate to the `researcher` subagent to identify:
- The core concepts that experts agree drive most outcomes in this topic
- The best resources (books, courses, docs, videos, repos) — prefer canonical/authoritative sources
- Common beginner traps to skip

Use `subagent_type: "researcher"`, `model: "haiku"`.

Prompt:
```
text: What are the 20% of concepts in [TOPIC] that drive 80% of practical results? List the highest-signal resources (books, courses, official docs, key papers/repos) a motivated learner should use to master those concepts in ~20 hours. Flag common time-wasters to skip.
mode: deep-research
```

### Step 3: Build the plan

Synthesize the research into 10 sessions. Each session:

- **2 hours total**: ~105 min learning + ~15 min review
- **One clear learning objective** per session — a concrete capability, not a vague theme
- **Progression**: foundations → core mechanics → applied practice → integration
- **Concrete resources**: name the specific chapter, video, doc page, or exercise — not "read about X"
- **Hands-on bias**: at least half the sessions include building, coding, or solving problems
- **Review block (last 15 min)**: recall without notes, summarize in own words, list 1-2 questions to revisit

### Step 4: Present

Output format:

```markdown
# 20-Hour Plan: [Topic]

**Focus:** [one-sentence framing of the 20% being targeted]
**Prerequisites:** [what learner should already know, or "none"]

---

## Session 1 — [Title] (2h)
**Objective:** [concrete capability after this session]
**Learn (105 min):**
- [Resource + specific section/chapter/exercise]
- [Resource + specific section/chapter/exercise]
**Review (15 min):**
- [Recall prompt or summary task specific to this session]

## Session 2 — [Title] (2h)
...

[continue through Session 10]

---

## Capstone check
After Session 10, you should be able to: [3-5 bullet outcomes]

## Sources
- [Title](url)
- [Title](url)
```

### Constraints

- Do not pad sessions with filler. If the topic genuinely fits in fewer hours, say so and propose a shorter plan instead.
- Every resource must be named specifically (title + section). No "find a tutorial on X."
- The review block is non-negotiable — it's where retention happens.

## Teach mode

Loop with the user until they can explain the topic clearly on their own. This is an interactive teaching skill — do not produce a one-shot lecture and exit.

### Step 1: Calibrate

Ask **one** short question to anchor the explanation level:
> "What's your current familiarity with [topic] — never heard of it, vague idea, or some background?"

Skip only if the user has already told you their level.

### Step 2: Explain simply

Give the simplest honest explanation. Rules:
- Use plain language. No jargon — and if a term is unavoidable, define it inline.
- Use a concrete analogy or example. Abstract definitions come second.
- Keep it short: ~150-250 words. If the topic is large, explain **one core idea**, not all of it.
- End with: *"Now explain it back to me in your own words — pretend I've never heard of it."*

### Step 3: Grade the re-explanation

When the user re-explains, silently check against these:
- **Accuracy** — anything stated wrong?
- **Completeness** — any core piece missing?
- **Mechanism** — do they explain *why* it works, or just *what* it is?
- **Jargon leak** — did they lean on a word without unpacking it?
- **Analogy fit** — if they used one, does it actually hold?

### Step 4: Reflect back specifically

Respond with:
1. **What landed** — name 1-2 things they got right. Be specific, not generic praise.
2. **Gaps** — name each gap concretely. Quote or paraphrase the exact part. Don't list more than 2-3 at once.
3. **Re-teach only the gap** — not the whole topic again. Use a fresh angle (different analogy, different example) if the first didn't stick.
4. End with: *"Try again — focus on [the specific gap]."*

### Step 5: Loop

Repeat Steps 3-4 until the user's explanation passes all four checks. Then:
- Tell them clearly: *"You've got it. You can explain this on your own."*
- Optionally offer one harder follow-up question to stress-test (edge case, "what if...", or how it connects to a related concept).

### Constraints

- **Never** dump the full answer if they're struggling. Re-teach only the gap.
- **Never** accept a vague "yeah I get it" — make them re-explain in words.
- If they're stuck after 2 retries on the same gap, switch the analogy entirely. Don't repeat yourself louder.
- If the topic is genuinely too broad for one loop (e.g., "explain calculus"), narrow it with them first: *"Calculus is big — want to start with derivatives, integrals, or limits?"*
- This is a conversation, not a document. Keep each turn tight.
