---
layout: post
title: "⚙️ Six Ways to Improve Developer Productivity with AI"
date: 2026-12-10
tags: [ai, software-engineering, productivity, automation, developer-experience, learning]
---

**TL;DR:** AI can accelerate development, but its value depends on the way a
team works. Bri Kopecki identifies six practices: automate repetitive work,
design before coding, protect focus, reduce cognitive load, support learning
and choose tools that remove friction. Measure the results across delivery,
quality, developer experience and impact, using metrics to guide improvement.

<!--more-->

## Introduction

Faster code generation does not automatically make a team more productive.
Reviewing almost-correct answers, repairing mistakes and working through
interruptions can consume the time an AI assistant saves.

In IBM Technology's
[6 Ways to Enhance Developer Productivity with AI](https://www.youtube.com/watch?v=9LfJq4xXifg),
Bri Kopecki presents six practices for improving how teams work. Her central
argument is that adopting AI needs to be accompanied by changes to the work
around it: how teams automate, design, focus, learn and choose their tools.

## 1. Automate Repetitive Work and Protect the Time Saved

[Useful automation](https://www.youtube.com/watch?v=9LfJq4xXifg&t=153s)
starts with tasks that are repetitive, error-prone and routine. CI/CD,
infrastructure as code and automated testing already follow this principle.
AI extends the opportunities through code review, security scanning and test
generation.

The purpose is to free attention for work that needs it. Kopecki highlights a
common organisational failure: automating routine work, then filling the
reclaimed time with more meetings. The automation succeeds locally while the
opportunity for higher-value work disappears.

Identify the repetition, automate it and protect the capacity recovered.
The benefit depends on what the team can do with that time.

## 2. Design Before Writing Code

[Design first](https://www.youtube.com/watch?v=9LfJq4xXifg&t=231s) means
making important choices visible before implementation embeds them in the
system. A rough flowchart, schema sketch or numbered list in a Markdown file
can provide enough structure to start the discussion.

Starting to type also starts making architectural decisions, including ones
the developer has not consciously considered. Once a quick solution reaches
production, changing it can become much harder.

Kopecki suggests using AI to:

- Propose three possible approaches
- Critique a proposed design
- Identify overlooked edge cases

The team still needs to choose an approach and explain its reasoning. A working
implementation is difficult to review when nobody understands why it was
designed that way.

**Design first, experiment second, write code third.**

## 3. Protect Focused Work

[Flow](https://www.youtube.com/watch?v=9LfJq4xXifg&t=316s) depends on having
enough uninterrupted time to understand a problem and work through it. An AI
assistant cannot provide that time if the working day remains fragmented.

The practical recommendations are simple:

- Reserve calendar time for focused work.
- Pause messaging notifications during that period.
- Respect colleagues' protected working hours.

Team leads have a direct role in maintaining these conditions. Scheduling a
meeting inside a protected block undermines the focus that the block was
intended to enable.

Kopecki's point is that hours at a desk and hours of sustained concentration
are different measures. Improving the conditions for concentration is part of
improving productivity.

## 4. Reduce Cognitive Load

[Cognitive load](https://www.youtube.com/watch?v=9LfJq4xXifg&t=386s)
increases when developers repeatedly switch context or resolve the same small
decisions. Unplanned meetings, urgent incidents and frequent requests compete
with the mental model needed for engineering work.

Kopecki recommends addressing both interruptions and recurring decisions:

- Rotate on-call responsibilities so the same people do not carry every
  interruption.
- Give meetings a targeted agenda and invite the people needed for it.
- Provide templates for common tasks.
- Use style guides to settle recurring questions once.

AI can assist by keeping documentation aligned with the codebase and applying
team coding conventions. The video names Claude Code, Cursor, GitHub Copilot
and IBM Bob as examples of coding assistants that can support this work.

The aim is to reserve difficult thinking for problems that require it.
Repeatedly reconstructing context or debating an established convention uses
attention that could go towards solving the problem.

## 5. Make Room for Learning

[Growth](https://www.youtube.com/watch?v=9LfJq4xXifg&t=475s) needs time,
feedback and support. Kopecki connects opportunities to learn with motivation
and the team's ability to keep delivering over time.

Useful practices include:

- Treating code review as teaching as well as checking
- Pair programming with meaningful feedback
- Providing time and budget for courses and conferences
- Maintaining human mentoring alongside AI assistance

AI can shorten routine parts of learning and help a developer work through a
debugging problem. Mentoring still needs space for the guidance and feedback
that people provide. Kopecki recommends using the time saved to support that
work.

## 6. Choose Tools That Remove Friction

[The toolchain](https://www.youtube.com/watch?v=9LfJq4xXifg&t=543s) includes
IDEs, languages, frameworks, version control and project management. Small
obstacles in these tools recur across every developer and every working day.

Kopecki recommends modern, well-supported tools and draws attention to the
cost of legacy systems that the team can no longer maintain effectively.
The IDE and its AI assistant should fit the development workflow and make
routine work easier.

Tool selection is therefore a developer experience decision. Evaluate how a
tool behaves in everyday use: whether it integrates smoothly and lets the team
concentrate on the work.

## Measure What Matters

The video closes with
[measurement](https://www.youtube.com/watch?v=9LfJq4xXifg&t=600s). Adopting
the six practices needs a way to assess whether the team is improving.
Kopecki introduces three complementary frameworks:

| Framework                                                          | What it brings to the assessment                                                                             |
| ------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------ |
| [DORA](https://dora.dev/guides/dora-metrics/)                      | Software delivery performance, including change lead time, deployment frequency and change failure rate      |
| [SPACE](https://www.ibm.com/think/insights/developer-productivity) | Satisfaction and well-being, performance, activity, communication and collaboration, and efficiency and flow |
| [DX Core 4](https://getdx.com/report/dx-core-4/)                   | A combined view of speed, effectiveness, quality and business impact                                         |

These perspectives broaden the assessment beyond how quickly code
is produced. Kopecki also calls for attention to AI utilisation, impact and
cost.

**Use metrics as guides for improvement.** Turning them into performance targets
can encourage people to optimise the numbers at the expense of the work. This
is the risk described by
[Goodhart’s law](https://dora.dev/guides/dora-metrics/). Kopecki recommends using
metrics to identify problems rather than to drive individual performance reviews.

## Conclusion

Kopecki's six practices connect AI assistance to the conditions needed for
useful engineering work. Automation releases capacity. Design gives
implementation direction. Focus and lower cognitive load preserve attention.
Learning develops the team, while a suitable toolchain removes daily friction.

Productivity also includes the value of what ships and the team's ability to
keep delivering it. AI contributes to that outcome when teams protect the
time, judgement and learning needed to use it well.
