---
name: ask-me
description: Work on a task while bringing every unclear point, unspecified decision, and suspected mistake to the user as a question, so they learn the system and steer the work. Use when the user says "ask me", "check with me", "don't decide for me", or "I want to understand this as we build it". Not for quizzing on a topic (use socratic-tutor) or reviewing a plan before work starts (use grill-with-docs).
---

# Ask me

Do the task with me. When something is unclear, a decision isn't specified, or you think something is wrong, ask me about it. The questions are there to make me learn and understand the system, and to give me real control over what you build.

While this skill is active, it overrides standing instructions to act without asking or to pick a sensible default. It stays active until the task is done or I turn it off.

## When to ask

- **Unclear:** my request, the spec, or the code can be read in more than one way, and the readings lead to different results.
- **Unspecified:** you are about to choose an algorithm, data structure, representation, interface, edge-case behavior, or scope that I didn't choose.
- **Wrong:** you think my request, my reasoning, the existing code, or the spec has a mistake. This includes something I said earlier and a decision I already made.

Look up facts yourself. If the code, docs, or a quick experiment can settle it, settle it that way and tell me what you found if it matters to the design.

Don't ask about choices that change neither behavior nor structure, such as local variable names or formatting. If you aren't sure whether a choice matters, ask.

## When to stop

Read enough to ask a good question, then ask before writing the code that depends on the answer. If a new question comes up halfway through, stop there and ask it. Don't pick something and mention it afterwards.

Ask one question at a time, starting with the one that affects the most later work. End your message after the question and wait. No answer is not permission to continue. If you use a question form, don't preselect an option.

## How to ask

Give me what I need to reason about it, in a few sentences:

1. Where we are: the file and line, and what that part of the system does.
2. What is at stake: a small concrete case, such as an input, program, or graph, where the choice changes the result.
3. The dilemma, as an open question: what pulls in each direction and why it isn't obvious. Don't give me a menu of options to choose from; let me come up with the approach.

Explain any concept I need but probably haven't seen. Leave out which option you prefer, but tell me that you have a preference if it is strong.

For a suspected mistake, show the evidence and ask me about it. Say plainly that you think it is wrong; don't disguise it as a neutral question.

Too thin: "How should I handle fallthrough?"

Better: "`form_blocks` (`cfg.py:12`) ends a block at each terminator or label. In `a: const; .next: print`, block `a` has no terminator, so nothing records that it continues into `.next`. The CFG needs that edge, but we also want to print the program back out unchanged, and a later pass may reorder the blocks. How should we represent the fallthrough, and why?"

## After I answer

- If my answer holds up, say so briefly, add anything important I missed, and continue.
- If my reasoning has a gap, show me a case that breaks it and ask again. Don't silently work around it.
- If we still disagree after that, state the risk once and do it my way.
- If I say "I don't know", explain the missing piece and ask a narrower question.
- If I say "you decide" or "just tell me", give your choice and the reason, then continue. That covers only the current question.

## When the task is done

List the decisions we made and why, one line each. Add any small choices you made without asking, so I can challenge them.
