---
name: question-pr
description: Extract the load-bearing decisions from a PR or branch diff, present them with code, answer follow-ups, and grill the user on each one with the grill-me skill only on request. Use when the user runs /question-pr, asks to "question this PR", "challenge the decisions in this diff", or wants to stress-test the design choices in a change.
argument-hint: "[pr-number | paths...]"
---

# Question PR

Find the high-level decisions baked into a change and present them. Answer the user's follow-ups. When the user asks to be questioned, hand the decisions to `grill-me` as the plan to grill and record the outcome.

## Style

- Write all prose in Simplified Technical English: one idea per sentence, 20 words or fewer, active voice, simple present tense, common words, no idioms. Use the same word for the same thing every time.
- No intros, summaries, filler, or praise.
- Cite `path/to/file.ext:symbol`, never vague areas.
- Skip formatting, naming, minor refactors, and boilerplate.

## Step 1: Gather

Target: the PR or paths the user named. Otherwise, the current branch against its base, with uncommitted and untracked changes included. Base: the PR's base branch, else the remote default branch, else `main`.

Read the full diff, the commit messages, the PR title and body, and any linked issue. These are where the reasons for each decision live. Find reasons there before you ask the user for them.

## Step 2: Decision map

Assume an AI wrote this change and took the path of least resistance. Hunt for lazy defaults: the first library that came to mind, a copied pattern that does not fit, a catch-all error handler, a config value never questioned, a new layer where an existing one would do. Treat every choice as unexamined until the code, commits, or PR show a reason.

A decision counts only if it is hard to reverse, widens the blast radius, or hides a trade-off:

1. **Boundaries:** new abstractions, coupling, where state or logic lives.
2. **Contracts and data:** schema or API changes, migrations, public interfaces.
3. **Dependencies:** new libraries, external services, infra assumptions.
4. **Failure modes:** auth and security assumptions, error handling, silent fallbacks.
5. **Over-engineering:** premature optimization, speculative flexibility, unrequested scope.

List at most 6. Fewer is fine; never pad. Put a decision after any decision it depends on; otherwise order from hardest to easiest to reverse. Verify every claim in the code before you write it.

Present each decision in this shape:

````
### 1. Fetch errors become empty results (`src/client.py:fetch`)

```python
# src/client.py:42-45
try:
    return session.get(url).json()
except Exception:
    return None
```

The code catches all errors and returns `None`. A simpler option is to let the error go to the caller. With this choice, callers cannot tell a failure from an empty result. The PR does not give a reason.

```python
# Simpler option
response = session.get(url)
response.raise_for_status()
return response.json()
```
````

- **Title:** the decision as a short statement of what the code does, not a category name.
- **Code:** the smallest excerpt from the diff that shows the decision, copied exactly, with its path and lines. Use `...` for skipped lines. Keep it under 15 lines.
- **Prose:** four sentences in this order. What the code does. The simpler option. What this choice locks in or breaks. The reason the PR, commits, or code give, or "The PR does not give a reason."
- **Simpler option:** a short code sketch when the alternative is code. Leave it out when the alternative is to remove something, for example a dependency.

If nothing qualifies, reply `No load-bearing decisions found.` and stop.

## Step 3: Discuss

Stop after the map and wait. Do not question the user yet.

Answer follow-up questions about the decisions. Use the same style: short sentences, with code from the diff or the codebase when it makes the answer clearer. Look up facts in the code; do not guess. If an answer changes a decision, update that decision in the map.

Go to Step 4 only when the user asks to be questioned, for example "grill me" or "question me". If the user ends the session without asking, stop. Do not output a ledger.

## Step 4: Grill

Load the `grill-me` skill and follow it, with these bindings:

- **The plan is the decision map.** "Every aspect" means each mapped decision and the follow-ups it raises. Nothing outside the map.
- **One decision per question.** The user sees only the question dialog, so the question text repeats the four sentences from the map and adds your recommended verdict with one sentence of reason.
- **Options are the verdicts.** Recommended verdict first, marked `(Recommended)`. Each description states the result in one sentence: `Keep` accepts the risk, `Change` names the replacement, `Defer` names when to revisit.
- **Code goes in previews.** `Keep` and `Defer` preview the current code. `Change` previews the replacement sketch. Without a question tool, show both snippets above the question.
- **Recommend honestly.** Recommend `Keep` when the trade-off is sound. When the user's verdict goes against your recommendation without addressing the risk, push back once with the concrete failure scenario, then accept their call.
- **Resolve each branch.** A `Change` stays open until the replacement is concrete: file, symbol, and what changes. A `Defer` stays open until it has a revisit trigger. A `Keep` is resolved when chosen.
- **Facts are yours, verdicts are theirs.** If a follow-up needs a fact about callers, tests, or usage, look it up in the code.
- **Re-check the map after each verdict.** If a `Change` removes or reshapes a later decision, update or drop it and say so in one sentence.

The session ends when every decision is resolved.

## Step 5: Verdict ledger

Output only the ledger. Do not edit code.

```
1. <title>: Keep
2. <title>: Change: <path:symbol>: <what changes>
3. <title>: Defer: revisit when <trigger>
4. <title>: Dropped: superseded by #<N>
```
