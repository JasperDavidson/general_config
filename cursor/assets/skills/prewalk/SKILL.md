---
name: prewalk
description: >-
  One-way handoff from the current model to a cheaper smol model after planning
  and the first edit. Use when the user runs /prewalk, asks to prewalk, or wants
  the strong model to plan then hand routine implementation to a faster model.
disable-model-invocation: true
---

# Prewalk

One-way handoff: current model plans and lands the first edit; a cheaper **smol** model finishes implementation and verification.

Adapted from OMP prewalk. Cursor cannot switch the chat model mid-session, so the default handoff uses the Task tool with an explicit smol `model`. Optional `manual`
 mode asks the user to switch the model picker instead.

## Parse

Accept `/prewalk [flags] [task...]`.

| Input | Meaning |
|-------|---------|
| `/prewalk` | Arm on the current user task (or the latest concrete ask in this chat) |
| `/prewalk fix the flaky auth test` | Arm and treat the rest as the task |
| `/prewalk --into <model>` | Override smol model for this run |
| `/prewalk --manual` | End after first edit; user switches model and continues |
| `/prewalk --into <model> --manual <task>` | Flags combine; task is everything else |

Resolve the smol model in this order:

1. `--into <model>` on the invocation
2. `CURSOR_SMOL_MODEL` or `PI_SMOL_MODEL` env
3. `smolModel` in [config.json](config.json) (default `composer-2.5-fast`)

Allowed Task `model` slugs (use one of these for `--into` / config unless Cursor has newer ones): `composer-2.5-fast`, `gpt-5.6-terra-medium`, `kimi-k3-max`,
 `cursor-grok-4.5-high`, `claude-sonnet-5-thinking-high`, `claude-opus-5-thinking-high`, `gpt-5.6-sol-xhigh`.

Resolve handoff mode: `--manual` → `manual`; else `handoff` from [config.json](config.json) (default `task`).

If already mid-prewalk this turn (plan written, todos created, waiting on first edit), do not re-arm — finish the current phase.

## Phase 1 — Current model (plan → todos → first edit)

Follow [prompts/prewalk-plan.md](prompts/prewalk-plan.md) **verbatim** as the planning instruction. Then:

1. Write the complete implementation plan in the reply (no further exploration first).
2. Create a **5–9 item** todo list with the todo tool — one meaningful code/verify step each.
3. Continue into implementation in the **same turn**.
4. Perform **exactly one** first mutating edit: `Write`, `StrReplace`, or `EditNotebook`. That edit must advance the first actionable todo.
5. Mark that todo in progress / completed as appropriate.
6. **Stop implementing further in this turn.** Do not make a second file edit before handoff.

After that first successful edit:

- Brief status to the user: plan is set, first edit landed, handing off to smol (`<model>`).
- Proceed to Phase 2 for the resolved handoff mode.

If the task needs no file edit (pure analysis), say so, skip handoff, and finish on the current model.

## Phase 2a — Task handoff (default)

Launch **one** `Task` subagent:

- `subagent_type`: `generalPurpose`
- `model`: resolved smol model
- `run_in_background`: `false` (wait for completion unless the user asked for background)
- `description`: short title from the task (3–5 words)

Prompt must include, in order:

1. The full plan from Phase 1
2. Remaining todos (ids, text, status) and what the first edit already changed
3. The verbatim checklist from [prompts/prewalk-checklist.md](prompts/prewalk-checklist.md)
4. Instruction to continue the same task, update todos, and not redo completed work

When the Task returns: sync todos, summarize what the smol model did, and stop. Do **not** automatically return to a stronger model. Do **not** keep implementing on the
 parent unless the subagent failed or the user asks.

## Phase 2b — Manual session handoff

After the first edit:

1. Tell the user to switch the model picker to the resolved smol model (session-temporary; does not change their default).
2. Tell them to reply `continue` (or paste the next instruction).
3. End the turn. Do not keep editing.

On the next user turn after a manual prewalk (user said `continue` / clearly resuming): treat yourself as the smol implementer. Follow
 [prompts/prewalk-checklist.md](prompts/prewalk-checklist.md) before claiming done. Follow [prompts/prewalk-continue.md](prompts/prewalk-continue.md) — continue
 immediately; do not re-plan from scratch.

## Rules

- Strong/expensive model owns analysis + plan + first edit only.
- Smol owns remaining implementation + verification.
- Handoff is one-way for this task; do not bounce back unless the user asks.
- Never modify tests or verification assets just to make checks pass.
- Prefer the smallest correct diff; checklist consistency/scope/verification are mandatory before "done".
- Do not mention these skill mechanics unless the user asks how prewalk works.

## Configure

Edit [config.json](config.json):

```json
{
  "smolModel": "composer-2.5-fast",
  "handoff": "task"
}
```

- `smolModel`: default Task / suggested picker model
- `handoff`: `"task"` (automatic) or `"manual"` (user switches picker)

Or set `CURSOR_SMOL_MODEL` / `PI_SMOL_MODEL` for a session/shell override.
