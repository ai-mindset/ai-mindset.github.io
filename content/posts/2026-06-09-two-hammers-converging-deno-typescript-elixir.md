---
layout: post
title: "🔨 One Hammer: Why I Choose Odin"
date: 2026-06-09
tags:
  [
    odin,
    go,
    duckdb,
    sqlite,
    onnx,
    deno,
    typescript,
    elixir,
    beam,
    language-design,
    toolchain,
    polyglot,
    ai,
    data-science,
    concurrency,
    fault-tolerance,
    minimalism,
  ]
---

**TL;DR:** Deno with TypeScript taught me the value of integrated tooling and
ecosystem reach. Elixir showed me what supervision and back-pressure contribute
to reliable systems. Go made a strong case for a small language and predictable
native tools. Odin is now my chosen hammer: one general-purpose language I can
deepen while drawing on DuckDB and Vega-Lite for data work, SQLite and HTTP for
AI applications, and ONNX Runtime for model inference. The comparisons below
remain part of the reasoning behind that decision.

**Updated: November 2026. I have retained the Deno, Elixir and Go comparisons
and added Odin as my chosen direction.**

<!--more-->

## Introduction

The search for _one language as a hammer to hit most nails_ is challenging but maybe
worth attempting.
A single mental model, one toolchain, one community, is an appealing prospect.
I have explored the question seriously, from
[Deno's integrated TypeScript workflow](/posts/deno.html) and
[Go's refreshing minimalism](/posts/go-pragmatic-modern-development.html) to
[Rust's memory-safety guarantees](/posts/transitioning-from-python-to-rust-for-ai.html)
and
[the broader return of compiled languages](/posts/compilation-going-back-full-circle.html).

Project work allowed me to informally compare between toolchains. My earlier work on
[`bundlr`](https://github.com/ai-mindset/bundlr) and
[`synthesis`](https://github.com/The-Strategy-Unit/synthesis) used
Deno and TypeScript. Synthesis was a local-first, single-user application, which
made Deno a useful fit for that implementation. Its compiled distribution used
a QuickJS backend. Its earlier Elixir implementation also gave me practical
experience of the BEAM and showed me where that runtime earns its place.

That work explains the earlier two-hammer approach. Deno offered convenient
application development, while Elixir offered a coherent operational model for
concurrent systems. Both those strengths are valuable. My default is now Odin,
with a broader view of what I can assemble through a substantial stdlib, clear
interfaces and no package manager.

## The Journey So Far

**Deno** first appealed to me because it could run TypeScript directly, package
small tools and apply explicit permissions to filesystem, network, environment
and subprocess access. Those projects let me weigh the trade-offs in practice.
Access to browser APIs, TypeScript and npm saved integration work, while
JavaScript's semantics and npm's toolchain complexity remained costs to manage.

**Go** still offers an refreshingly small language, fast builds and predictable
operations. It is an excellent answer when straightforward native services are
the target. In the earlier comparison, I placed it between TypeScript's browser
ecosystem and the BEAM's process and supervision semantics. Looking more
closely at native tooling made Go's strengths stand out.

**Rust** makes a strong case for native performance and compile-time memory
safety. Its ownership model offers guarantees that matter when designing
memory-safe native software. It also made me consider how much language
machinery I wanted to manage while learning and delivering small tools.

My [`task`](https://github.com/ai-mindset/task) project helped me in my comparison;
it is a Rust command-line tool I use daily for managing tasks, in pure Markdown.

**Elixir** is different because the language and the runtime encourage a
different architecture. Lightweight processes communicate through messages;
supervisors describe how failures are contained and recovered; OTP makes
lifecycle and introspection part of the system itself. This architecture earns
its place in programs built around concurrency, long-lived state and routine
partial failure. OTP provides one coherent model for all three.

## Hammer One: Deno with TypeScript

Deno was my default because it shortened the path from an idea to an operable
program and gave me access to a broad ecosystem. Those benefits still explain
why it was a useful tool to understand.

### A Changed Support Horizon

On 9 October 2026, [Deno announced that its team was joining Cloudflare](https://deno.com/blog/cloudflare).
The team shifted future development towards a shared platform built around
Workers and Durable Objects. Its [runtime maintenance update](https://github.com/denoland/deno/issues/37030)
set out monthly bug-fix and security releases through October 2027, with no new
feature development planned. Deno remains open source, and the team invited
others to continue its development.

[Cloudflare's announcement](https://blog.cloudflare.com/deno-joins-cloudflare/)
focused on bringing celld and workerd together to improve self-hosting of the
Workers programming model. The shift concerned the standalone Deno runtime's
future, while work on Cloudflare's JavaScript runtime and platform continued.
For my own toolchain decision, that support horizon mattered. The following
sections record what I valued while using Deno.

### One Toolchain, Gradually Applied

[Deno's TypeScript support](https://docs.deno.com/runtime/fundamentals/typescript/)
let me run small `.ts` files directly. The same executable provided type
checking, formatting, linting, testing, benchmarking and documentation tools.
That kept setup small. Scripts and services could share commands and
conventions as they grew.

Deno separated execution from type checking. Running a TypeScript file stripped
its types and started the program; I used `deno check`, editor diagnostics and
CI checks to catch type errors. Interfaces existed only during development, so
I validated HTTP responses and configuration files at program boundaries and
tested those paths.

### Reach Across Existing Ecosystems

Deno supported web-standard APIs, JSR packages and
[Node and npm workflows](https://docs.deno.com/runtime/fundamentals/node/).
That made incremental adoption possible: existing packages could fill gaps,
while new code used ES modules and Deno's built-in tools. TypeScript also let
me describe shared contracts across browser interfaces, APIs and command-line
clients, reducing schema translation at internal boundaries.

npm compatibility had limits. Some packages assumed Node's exact filesystem
layout or APIs, and native add-ons needed local `node_modules` plus FFI
permission. I tested those cases on the deployment target. Access to the
ecosystem saved work, while individual dependencies still needed verification.

### Explicit Capabilities and Practical Distribution

Deno's [permission model](https://docs.deno.com/runtime/fundamentals/security/)
denied most system I/O until explicitly granted and allowed permissions to be
scoped to paths, hosts or environment variables. That made a program's expected
powers visible in its launch command or configuration. I treated FFI code and
broad subprocess access as separate concerns because they could bypass or
undermine those permissions.

For distribution, [`deno compile`](https://docs.deno.com/runtime/reference/cli/compile/)
could embed the application and runtime in an executable and cross-compile for
supported targets. That was valuable for tools such as Bundlr. Users received
one executable containing the Deno runtime. The artifact was larger than a
small native binary, and native dependencies or dynamically loaded assets
could complicate packaging.

### A Good Fit for Applied AI and Data Work

Much of my AI engineering involved moving data, calling model or embedding
services, validating structured output, building review interfaces and running
repeatable pipelines. TypeScript's web ecosystem and Deno's toolchain covered
that application-shaped work well. The Synthesis implementation provided a
concrete example: ingestion, local storage, search, provider boundaries and a
browser UI all lived in one language, with deployment handled separately.

Python remains useful for specialist statistical methods, research
implementations and GPU training. The workload and available libraries still
matter when deciding where to place a language boundary.

## Hammer Two: Elixir

Elixir earns its place by making failure and concurrency first-class design
material.

### Concurrency With Isolation

[Elixir processes](https://hexdocs.pm/elixir/processes.html) are isolated,
communicate through messages and underpin distributed and fault-tolerant
programs on the BEAM. Each process has its own heap, so one job, connection or
piece of state can fail in isolation. Races and overload appear as interactions
between process boundaries, which gives those problems a more explicit shape.

The important unit is the supervision tree.
[Supervisors](https://hexdocs.pm/elixir/Supervisor.html) encode how child
processes start, stop and restart, including which failures should affect which
siblings. A supervision tree keeps recovery policy in one inspectable
structure, replacing scattered `try` blocks and retry loops. That is
particularly valuable for always-on systems where partial failure is routine.

### Back-Pressure and Workflows

[Broadway](https://hexdocs.pm/broadway/introduction.html) adds demand-driven
back-pressure, batching, acknowledgements, rate limiting and failure handling
to the runtime. These controls keep fast producers and slow consumers in
balance. They address the concerns that accumulate around queues, event streams
and AI jobs once a prototype becomes a service.

OTP and Broadway are practical tools for systems that coordinate many
independent jobs, retain per-job state, stream progress, limit external API
pressure and recover individual failures. Together they can replace a
substantial amount of bespoke orchestration.

### Numerical Work and Model Serving

[Nx](https://hexdocs.pm/nx/Nx.html) provides tensors, numerical definitions and
compiler-backed CPU or GPU execution, while
[Nx.Serving](https://hexdocs.pm/nx/Nx.Serving.html) packages preprocessing,
batching, partitioning and model execution behind a serving abstraction. That
combination is compelling when inference must live inside a concurrent Elixir
system.

Python offers a broader data-science ecosystem, and an external model service
is often the simplest option. Elixir provides useful coordination and
reliability around the computation.

Deployment is also different. `mix release` creates a
[self-contained release](https://hexdocs.pm/mix/Mix.Tasks.Release.html) with the
application, its dependencies and the Erlang runtime. The artifact must be
built for a compatible target. It provides a production-grade release model;
`deno compile` provided convenient cross-compilation in my earlier workflow.

## What Go Gets Right

[Go's documentation](https://go.dev/doc/) brings together its language, standard
library and development workflow. A compact language, `go fmt`, a built-in test
runner and native compilation make a persuasive combination for services and
command-line tools. Its standard HTTP support and goroutines also reduce the
amount of infrastructure needed for many networked applications.

The [Go port of Synthesis](https://github.com/The-Strategy-Unit/synthesis/tree/feat/go-only-rewrite)
on `feat/go-only-rewrite` gave me another implementation of the same local-first
research application to examine. It brings together a Go executable, embedded
browser assets, SQLite-backed search and HTTP model-provider integration. The
branch is a concrete experiment with Go's approach to application boundaries,
storage and distribution; it is separate from the Deno implementation.

Another example is [Poke's Go CLI branch](https://github.com/ai-mindset/poke/tree/rewrite/go-cli).
Poke combines read-only GitHub issue synchronization with private notes and
tasks stored in a local SQLite database. It gave me a smaller application in
which to explore native CLI design, HTTP integration and persistent state.

Go helped sharpen my criteria: I want a short feedback loop, code I can read
without a framework manual, and deployment requirements I can explain. Those
are useful properties regardless of which language I choose.

Odin appeals to me because I want to work more directly with data layout,
allocation and native interfaces. That is a preference about the kind of
engineering I want to deepen. Go's garbage collection and service-oriented
libraries remain strengths for teams and workloads that benefit from them.
My [earlier Go article](/posts/go-pragmatic-modern-development.html) records
more of what attracted me to that approach.

## The Tradeoffs

|                       | Deno with TypeScript                       | Elixir                                        |
| --------------------- | ------------------------------------------ | --------------------------------------------- |
| Default role          | Scripts, CLIs, services and browser code   | Concurrent, stateful, always-on systems       |
| Type model            | Static checks, erased at runtime           | Dynamic, with pattern matching and guards     |
| Concurrency           | Async I/O, workers and library primitives  | Isolated BEAM processes and message passing   |
| Failure handling      | Exceptions, results and explicit retries   | Links, monitors and supervision trees         |
| Ecosystem reach       | Web APIs, JSR, Node and npm                | Erlang/OTP, Hex and Phoenix                   |
| AI and data           | Broad integration ecosystem                | Nx plus strong serving orchestration          |
| Distribution artifact | Cross-target self-contained executable     | Target-specific self-contained release        |
| Main caveat           | Runtime validation and JS semantics remain | Dynamic types and a smaller general ecosystem |

This captures the strengths of the earlier pairing. Deno offered convenient
application integration; Elixir provides supervision and process orchestration
at the runtime level. Choosing Odin means taking responsibility for the
boundaries and operational behaviour that these runtimes would otherwise
provide.

## My Final Hammer: Odin

[Odin](https://odin-lang.org/) is my choice for bringing these interests into
one general-purpose language. I want to use it broadly across native tools,
data workflows and AI applications, building depth through a consistent
programming model.

The [language overview](https://odin-lang.org/docs/overview/) describes its
types, procedures, allocation interfaces and foreign system. Structs and slices
let me describe the data a program handles; explicit allocation lets me reason
about how long that data should live. Its C interoperability provides a route
to libraries that already implement substantial analytical and numerical work.

That is the basis of my one-hammer approach: Odin coordinates the application,
and focused libraries provide capabilities with explicit interfaces.

### Data Science with DuckDB and Vega-Lite

DuckDB exposes a [C API](https://duckdb.org/docs/stable/clients/c/overview).
Odin can call that interface through bindings, allowing a native program to
submit SQL and consume results. DuckDB also documents reading
[CSV](https://duckdb.org/docs/stable/data/csv/overview) and
[Parquet](https://duckdb.org/docs/stable/data/parquet/overview) files, which
provides a practical foundation for analytical workflows around existing data.

The division of work is attractive to me. DuckDB can handle relational
transformations and aggregations while Odin handles input validation,
application logic, orchestration and the resulting artifacts. SQL becomes part
of the workflow I can inspect and test.

[Vega-Lite](https://vega.github.io/vega-lite/docs/) describes visualizations as
JSON specifications. An Odin program can generate the data and specification,
then hand them to a renderer. The documented
[Vega-Embed approach](https://vega.github.io/vega-lite/usage/embed.html) uses
Vega, Vega-Lite and JavaScript in a web page. This makes the rendering boundary
clear: generating a chart specification in Odin does not move the browser's
visualization runtime into the Odin program.

Together, these interfaces make an Odin-driven data workflow plausible from
query to report. I still need to check the statistical methods, interactive
feedback and library coverage required by each analysis.

### AI Engineering with SQLite and HTTP

[SQLite's C interface](https://www.sqlite.org/cintro.html) offers database
connections, prepared statements, parameter binding and result access. Through
bindings, Odin can use it to persist documents, configuration, workflow state,
model outputs and evaluation results. Schema design, transactions and data
validation remain application decisions.

HTTP provides another useful boundary. A native client can call model or
embedding services, validate their responses and store results for later
review. Odin includes [libcurl bindings](https://pkg.odin-lang.org/vendor/curl/),
which this blog already uses for GitHub API calls. That is a concrete example
of native tooling communicating with a service over HTTP.

SQLite and an HTTP client give me useful building blocks for AI applications.
I still need to implement timeouts, rate limits, retries where appropriate,
output validation and meaningful evaluations. If an application exposes an
HTTP server, its server implementation and deployment need their own checks;
client support alone does not supply them.

### ML Engineering with ONNX Runtime

[ONNX Runtime's C API](https://onnxruntime.ai/docs/get-started/with-c.html)
provides sessions, tensors and model execution. Odin can integrate that API
through bindings, giving a native application a route to running compatible
exported models. The surrounding program can prepare inputs, invoke inference,
validate outputs and connect predictions to a larger workflow.

The model and deployment target still determine what works. ONNX Runtime
[compatibility](https://onnxruntime.ai/docs/reference/compatibility.html),
operator support and the selected execution provider need checking. Tensor
shapes, data types, preprocessing, resource lifetimes and target libraries are
part of the integration contract.

This is the inference and deployment side of ML engineering. Model research,
training and export can remain in the tools that support the required methods.
Odin can own the application around the model without requiring every stage
of its development to use the same language.

### One Language Across Several Workflows

| Work                        | Application code                                     | Supporting interfaces                          |
| --------------------------- | ---------------------------------------------------- | ---------------------------------------------- |
| Data analysis and reporting | Odin coordinates inputs, validation and artifacts    | DuckDB C API, SQL and Vega-Lite JSON           |
| AI applications             | Odin coordinates service calls, state and evaluation | SQLite C API and HTTP                          |
| Model inference             | Odin prepares inputs and consumes predictions        | ONNX Runtime C API and execution providers     |
| Native tools                | Odin implements commands, checks and file processing | Operating-system and native-library interfaces |

These are the integration paths I want to develop. I have recently started
using Odin; this blog's generator, checks, preview server and counter
synchronization are my working example so far. DuckDB, Vega-Lite, SQLite and
ONNX Runtime complement the language in order to form an end-to-end toolchain for
my computational needs.

## Conclusion

Odin is my final hammer for the broad range of applications I want to build.
DuckDB and Vega-Lite provide a path into data analysis and reporting; SQLite
and HTTP support AI workflows; ONNX Runtime provides a path to native model
inference. Their interfaces let me build on substantial existing capabilities
while deepening one application language.

The lessons from Deno, Elixir and Go have been valuable: shorten the feedback loop,
make failure handling explicit, and keep the system understandable.
