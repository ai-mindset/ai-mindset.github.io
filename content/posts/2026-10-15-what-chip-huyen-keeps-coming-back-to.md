---
layout: post
title: "🔁 What Chip Huyen Keeps Coming Back To"
date: 2026-10-15
tags: [ai, ai-engineering, evaluation, agents, systems-thinking]
---

**TL;DR:** A convincing AI demo is only a starting point. Chip Huyen's talks
keep returning to the work that makes a system useful: choose a real problem,
learn what people value, evaluate the complete application, change the part
that actually failed, and operate it as conditions change. Tools and models
move quickly; these questions keep their value.

<!--more-->

In a [2020 Stanford seminar](https://www.youtube.com/watch?v=c_AUuTuPA5k&t=1596s),
Chip described production ML as a lifecycle from scoping to maintenance and
business analysis. Five years later, her [AI engineering anti-patterns](https://www.youtube.com/watch?v=tng20xPUpWg&t=895s)
began with a simpler question: does this problem need generative AI? The model
landscape changed, yet her attention stayed on the system around the model and
the people who use it. These six recurring ideas are this project's synthesis
of her talks and interviews, as opposed to a canon she proposed.

## 1. Find the user problem before choosing AI

Chip's first test is whether the proposed system improves an outcome people
care about. In her [energy-scheduling example](https://www.youtube.com/watch?v=tng20xPUpWg&t=895s),
she asks whether [simpler optimisation](https://www.youtube.com/watch?v=tng20xPUpWg&t=1018s)
could do the job. She does not claim that a non-AI method always wins; the point
is to compare candidates against the same user goal. Her earlier ML systems
advice likewise starts with the [problem rather than the model](https://www.youtube.com/watch?v=RUIcLaXGGcU&t=2176s).
As answers become easier to generate, she argues, [asking the right question](https://www.youtube.com/watch?v=wXKxQSk4l2Y&t=0s)
becomes more valuable. That is her judgement about the work, not a measured
economic trend.

The user goal can be surprising. A team debating the length of meeting
summaries learned that users mainly wanted [their own action items](https://www.youtube.com/watch?v=tng20xPUpWg&t=1133s).
That is a product discovery problem, even if a model generates fluent summaries.
Define the useful behaviour and the workflow it belongs to before optimising
the AI component. Chip's [written account of these product pitfalls](https://huyenchip.com/2025/01/16/ai-engineering-pitfalls.html) gives more detail on both examples.

## 2. Treat evaluation as a way to learn what to build

Evaluation has two jobs in Chip's account: [mitigate risk and uncover
opportunities](https://www.youtube.com/watch?v=IbKKPeuieFw&t=281s). To do
either, a team must describe the failures it cares about, then examine where
the [whole application](https://www.youtube.com/watch?v=IbKKPeuieFw&t=697s)
produced them. A correct answer can still be unhelpful to a user. The rubric
therefore needs examples, product context, and a clear account of what success
means to the people using the system.

Automated judges help teams inspect more outputs, but they are applications
with [prompts and models that can change](https://www.youtube.com/watch?v=tng20xPUpWg&t=1715s).
Chip recommends [human review with clear guidelines](https://www.youtube.com/watch?v=tng20xPUpWg&t=1837s)
to calibrate those scores and catch changing user needs. The amount of review
depends on the application's risks and resources. The core practice is to keep
quality connected to observed behaviour rather than a single dashboard number.

## 3. Diagnose the failure, then choose the intervention

In her [AIQCON talk](https://home.mlops.community/public/videos/debugging-ai-applications),
Chip groups application failures into six categories and focuses on three:
[information, behaviour, and
latency failures](https://www.youtube.com/watch?v=RjbzWjw-lJA&t=132s).
Outdated or missing information may call for [retrieval or tool access](https://www.youtube.com/watch?v=RjbzWjw-lJA&t=260s).
A factually correct response that misses the user's intent, or breaks a
required format, calls for [different checks](https://www.youtube.com/watch?v=RjbzWjw-lJA&t=575s).
Slow responses require [more than one latency measure](https://www.youtube.com/watch?v=RjbzWjw-lJA&t=797s).
These categories help locate the problem before selecting a technique.

Her ACM talk makes the next decision concrete: try clear prompts and examples,
then [simple retrieval](https://www.youtube.com/watch?v=a9YAMqT-nQE&t=1739s),
and consider more complex retrieval or fine-tuning when the failure mode
justifies it. The paths can also [work together](https://www.youtube.com/watch?v=a9YAMqT-nQE&t=1768s).
This is a way to run informative experiments, not a mandatory ladder. The
smallest inspectable system gives each added layer a baseline to improve.

## 4. Operate the changing system around the model

In 2020, Chip described a production lifecycle spanning [scoping, data,
development, deployment, monitoring, maintenance, and business analysis](https://www.youtube.com/watch?v=c_AUuTuPA5k&t=1596s).
She distinguished a quick deployment from [reliable operation](https://www.youtube.com/watch?v=c_AUuTuPA5k&t=835s):
teams need to detect failures, diagnose them, and recover as data and the
environment change. Foundation models can shorten the path to a first demo,
but the product still has a lifecycle. The model sits among retrieval,
routing, conventional software, feedback, and other ML components, chosen for
the [system's actual constraints](https://www.youtube.com/watch?v=9-czb-zEKTE&t=478s).
Her [platform architecture](https://huyenchip.com/2024/07/25/genai-platform.html)
details more of these surrounding components.

Her 2023 production talk adds newer boundaries: [prompts may need re-evaluation
when a model changes](https://www.youtube.com/watch?v=spamOhG7BOA&t=739s);
provider use changes the [privacy boundary](https://www.youtube.com/watch?v=spamOhG7BOA&t=540s);
and [language choice affects behaviour and token cost](https://www.youtube.com/watch?v=spamOhG7BOA&t=1028s).
The practical unit of operation is the complete application, with its data,
context, interfaces, latency, cost, monitoring, and users. A model score alone
cannot show whether that system continues to serve its purpose.

## 5. Give agents useful tools and a bounded role

Tool access lets a model [act inside a workflow](https://www.youtube.com/watch?v=D6v5rlqUIc8&t=264s).
It also creates dependent steps where mistakes can compound. Chip's numerical
[example of that risk](https://www.youtube.com/watch?v=D6v5rlqUIc8&t=397s)
is an illustration, not a measured failure rate for agents. Her response is
practical: [reduce or decompose long tasks](https://www.youtube.com/watch?v=D6v5rlqUIc8&t=616s),
keep deterministic steps in ordinary code, offer tools with clear purposes,
and [ask when intent is ambiguous](https://www.youtube.com/watch?v=D6v5rlqUIc8&t=1058s).

The same care applies to [context and memory](https://www.youtube.com/watch?v=D6v5rlqUIc8&t=1315s):
the agent needs relevant information, not an indiscriminate transcript of
everything it has seen. Grant autonomy progressively where evaluation shows
the workflow can [bear the consequences of action](https://www.youtube.com/watch?v=98o_L3jlixw&t=1780s).
That is a design judgement for each use case, not a universal tool count or
approval rule. Her [written discussion of agents](https://huyenchip.com/2025/01/07/agents.html)
examines tool selection and failure modes in more detail.

## 6. Learn the questions that outlive the tools

Chip recounts rewriting a TensorFlow-heavy course after a major release made
its tutorials age quickly. The [lesson she drew](https://www.youtube.com/watch?v=RUIcLaXGGcU&t=697s)
was to teach problem selection, trade-offs, and system design. Her study of
open-source AI repositories offered a [map of stack layers](https://www.youtube.com/watch?v=YSrTjnK1AKE&t=83s)
and the problems they address, while cautioning that [GitHub stars are an
imperfect measure of impact](https://www.youtube.com/watch?v=YSrTjnK1AKE&t=492s).
The map is useful for reasoning; a ranking tied to one sample and year can age.

That suggests a way to learn in a fast-moving field: work on a real problem,
use [focused study to fill gaps](https://www.youtube.com/watch?v=98o_L3jlixw&t=3297s),
and distinguish durable questions from [temporary model limitations](https://www.youtube.com/watch?v=98o_L3jlixw&t=405s).
In her 2026 return to _Super Data Science_, Chip again argues that
[systems thinking matters as narrow implementation skills become easier to
automate](https://www.youtube.com/watch?v=vi6UILzThgo&t=187s). Her view is
that AI changes engineering work; it does not remove the need to decide what
to build, test behaviour, and [own the result](https://www.youtube.com/watch?v=98o_L3jlixw&t=3607s).

## The throughline

These talks suggest a loop: define a useful outcome, observe where the system
fails, change the part that caused the failure, and keep testing as users and
conditions change. A model can speed up a demo. Whether that demo becomes a
reliable product depends on the surrounding choices.
