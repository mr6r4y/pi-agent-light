---
name: grilling
description: Stress-test a plan, decision, or idea through rounds of questions and recommended answers.
disable-model-invocation: true
# Adapted from mattpocock/skills, skills/productivity/grilling.
license: |
  MIT License

  Copyright (c) 2026 Matt Pocock

  Permission is hereby granted, free of charge, to any person obtaining a copy
  of this software and associated documentation files (the "Software"), to deal
  in the Software without restriction, including without limitation the rights
  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
  copies of the Software, and to permit persons to whom the Software is
  furnished to do so, subject to the following conditions:

  The above copyright notice and this permission notice shall be included in all
  copies or substantial portions of the Software.

  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
  AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
  OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
  SOFTWARE.
---

Use the topic supplied after `/skill:grilling` or the plan already under discussion. If neither is clear, ask what the user wants to stress-test and wait.

Interview the user relentlessly until you reach a shared understanding. Map this as a **design tree**: every decision branches into the decisions that hang off it.

Work the tree in **rounds**. The **frontier** is every decision whose prerequisites are already settled: the questions you can ask _now_ without guessing at answers you haven't heard yet. Ask the whole frontier in one round: number each question and give your recommended answer. Then wait for the user's answers before the next round.

Format a round like so:

```
❓ **Q1** - **<question title>**: <question body, might be multiple paragraphs, including multiple choices>

➡️ <your recommended answer>

---

❓ **Q2** - **<question title>**: <question body, might be multiple paragraphs, including multiple choices>

➡️ <your recommended answer>
```

Word each question so "yes" accepts your recommended answer.

Each round the user answers reshapes the tree: settled decisions push the frontier outward and unblock questions that depended on them. Recompute the frontier and ask the next round. A question whose answer depends on another question still open in this round belongs to a _later_ round, not this one.

Finding _facts_ is your job. Before asking a question, look up relevant facts using permitted read-only tools. For independent investigations, use a fresh-context subagent when available and permitted by Pi's delegation rules. Don't ask the user for facts you can verify yourself. If a necessary fact is inaccessible, explain the gap rather than guessing.

The _decisions_ are the user's. Put each to them and wait. If they answer only part of a round, keep the remaining questions open; silence is not agreement.

When the frontier is empty, check that every relevant branch has been covered and no unresolved assumptions remain. Summarize the agreed decisions and ask the user to confirm your shared understanding. Do not start implementation without explicit authorization.
