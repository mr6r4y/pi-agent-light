---
name: domain-modeling
description: Build and sharpen a project's domain model. Use when clarifying or challenging domain terminology, testing relationships between concepts, maintaining GLOSSARY.md or GLOSSARY-MAP.md, or recording or revising architecture decision records (ADRs). Not for simply looking up a term.
disable-model-invocation: true
# Adapted from mattpocock/skills, skills/engineering/domain-modeling.
license: MIT
---

# Domain modeling

Use the topic supplied after `/skill:domain-modeling` or the design already under discussion. If neither is clear, ask which concept or decision to work through. The goal is to settle the project's language as you design, not to summarize the conversation afterwards.

## Find the right context

Resolve project paths from the repository root. Read the relevant glossary, decisions, and project conventions before proposing changes. The two linked format guides below are relative to this skill's directory, not the project. Use absolute paths in Pi tool calls.

- **Single context:** Use `GLOSSARY.md` and `docs/adr/` at the repository root.
- **Multiple contexts:** If the root contains `GLOSSARY-MAP.md`, read it first. Follow its links to the relevant context's `GLOSSARY.md`. Keep context-specific decisions in that context's `docs/adr/` and system-wide decisions in the root `docs/adr/`. If the topic could belong to more than one context, ask which applies. The same word can legitimately mean different things in different contexts.

Create files lazily. No glossary is needed until the first term is settled, and no ADR directory until the first decision is recorded.

## While designing

- **Challenge conflicts immediately.** Quote the existing definition and ask which meaning is intended. “The glossary defines cancellation as ending an entire Order. Do you also mean removing one item?”
- **Sharpen vague language.** Propose precise terms instead of guessing. “By ‘account’, do you mean the Customer who pays or the User who signs in?”
- **Test relationships with concrete scenarios.** Pick an edge case that distinguishes the competing interpretations. “If two items have shipped and the third is cancelled, what is the status of the Order?”
- **Check claims against the code.** Inspect the relevant implementation and usages. Cite the conflicting behavior and distinguish today's behavior from the desired rule. If evidence is missing, say so. Don't silently change the code or the definition to make them agree.

## Capture terms as they settle

Read [GLOSSARY-FORMAT.md](./GLOSSARY-FORMAT.md) before writing. As soon as a term is resolved, update the appropriate `GLOSSARY.md` inline rather than batching changes at the end. If the task is read-only or edits are not authorized, present the proposed wording instead.

Define what the concept **is** in one or two sentences. Bold related terms and put rejected synonyms under `_Avoid_`. Keep implementation details, general programming concepts, requirements, open questions, and design decisions out of the glossary.

## Offer ADRs sparingly

Offer a new ADR only when **all three** are true:

1. **Hard to reverse:** changing course later would be costly.
2. **Surprising without context:** a future reader would wonder why the team chose this approach.
3. **A real trade-off:** there were credible alternatives and specific reasons to prefer one.

If any test fails, skip the offer. If the user accepts or has already requested an ADR, read [ADR-FORMAT.md](./ADR-FORMAT.md) before writing or revising it. Use the next number in the selected directory for a new decision. Record the context, choice, and reason, not a transcript of the discussion.
