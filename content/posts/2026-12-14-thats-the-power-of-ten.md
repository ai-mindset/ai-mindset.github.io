---
layout: post
title: "🛡️ The Power of Ten - Rules for Reliable Code"
date: 2026-12-14
draft: false
tags:
  [software-engineering, reliability, safety, c, static-analysis, production]
---

**TL;DR:** Gerard Holzmann's Power of Ten reduces a coding standard to ten rules
that people can remember and tools can check. Simple control flow, bounded
execution, predictable memory use, small functions and explicit checks make
critical code easier to analyse. The rules primarily target C in systems where
failure can cost lives. For everyday engineering, the useful lesson is to choose
constraints that address real risks and enforce them continuously.

<!--more-->

## Introduction

A coding standard has limited value if nobody reads it and compliance depends on
somebody remembering every rule during review. Adding more rules can make that
problem worse.

The
[NASAs Insane Rules for Code That Can't Crash](https://www.youtube.com/watch?v=pZzjha-xHJs),
video explains Gerard Holzmann's
[The Power of Ten: Rules for Developing Safety Critical Code](https://spinroot.com/gerard/pdf/P10.pdf).
The video walks through the ten rules and the failures they aim to prevent.
Holzmann is being practical: keep the standard short, make its requirements
specific and enable tools to check compliance.

I'm always after simplicity and a fact-based approach. A restricted program
gives both reviewers and analysis tools fewer behaviours to reason about or
disagree on. The restrictions help establish solid foundations before the
software reaches production.

## Predictable Control Flow and Resources

### 1. Keep Control Flow Simple

[The first rule](https://www.youtube.com/watch?v=pZzjha-xHJs&t=44s) excludes
`goto`, `setjmp`, `longjmp` and both direct and indirect recursion. A function
must not call itself, including through a chain of other functions.

Removing recursion makes the function call graph acyclic. This helps tools
establish limits on call depth and stack use. The video's recursive summation
example shows the risk of a missing or incorrect stopping condition: each call
creates another call until execution fails.

### 2. Give Loops a Provable Upper Bound

[Every terminating loop](https://www.youtube.com/watch?v=pZzjha-xHJs&t=109s)
needs a fixed maximum number of iterations that a checking tool can establish
without running the program. An expectation that a loop will eventually finish
is insufficient.

When traversing a linked list, for example, impose a maximum traversal count and
return an error if more work remains after that limit. Deliberately
non-terminating loops, such as a scheduler, have a different obligation: the
analysis should establish that they continue running as intended.

### 3. Allocate Memory Before Normal Operation

[After initialisation](https://www.youtube.com/watch?v=pZzjha-xHJs&t=155s), the
program must avoid dynamic memory allocation. Reserve the required heap storage
before normal operation begins.

This removes dependence on allocation succeeding later and reduces exposure to
unpredictable allocator behaviour and allocation-related errors. Combined with
bounded stack use, it supports a predictable memory budget. Buffer boundaries
and access still need checking; preallocation alone cannot make every memory
operation safe.

## Code That Can Be Reviewed Locally

### 4. Keep Each Function on One Page

[A function should fit on a printed page](https://www.youtube.com/watch?v=pZzjha-xHJs&t=206s),
roughly 60 lines with one statement or declaration per line.

The purpose is to make each function understandable and verifiable as a logical
unit. Compressing several statements onto one line misses that purpose. A
function spread across several screens makes it harder to keep its assumptions,
branches and effects in mind during review.

### 5. Check Assumptions with Meaningful Assertions

[The assertion rule](https://www.youtube.com/watch?v=pZzjha-xHJs&t=243s) calls
for an average of at least two assertions per function across the code. These
checks expose conditions that the program assumes cannot happen.

An assertion might check an internal range or a relationship between values. It
must have no side effects, and failure needs an explicit response. Adding
`assert(true)` cannot satisfy this requirement: the check must contribute
information. The average encourages developers to make assumptions visible
without prescribing the same number of checks in every function.

### 6. Use the Smallest Possible Scope

[Declare data close to where it is needed](https://www.youtube.com/watch?v=pZzjha-xHJs&t=281s).
Keeping a variable inside a function or block reduces the code that can access
it and the places that might explain an incorrect value.

This makes diagnosis easier and discourages reusing one variable for several
unrelated purposes. Smaller scope also makes the dependencies of a piece of code
easier to see.

### 7. Check Results and Validate Inputs

[Check the return values of non-void functions](https://www.youtube.com/watch?v=pZzjha-xHJs&t=312s)
and validate parameters inside the functions receiving them. A failed file save
must not silently become a successful operation in the caller's view.

The rule allows an explicitly discarded result where success and failure would
lead to the same action. In C, a cast to `(void)` records that decision; less
obvious cases need justification. The central requirement is that failure
handling be deliberate and visible.

## Keep C Features Analysable

### 8. Limit the Preprocessor

[Restrict preprocessing](https://www.youtube.com/watch?v=pZzjha-xHJs&t=387s) to
header inclusion and simple macros. Complex expansion obscures the code that
people and tools need to understand. Macros must expand into complete syntactic
units; token pasting, variadic macros and recursive expansion are excluded.

Conditional compilation also increases the number of program variants. Ten
independent binary switches can produce up to 1,024 configurations, increasing
the verification burden. A small source file can therefore conceal a much larger
set of behaviours than its length suggests.

### 9. Restrict Pointers

[Allow at most one level of pointer dereferencing](https://www.youtube.com/watch?v=pZzjha-xHJs&t=423s)
and exclude function pointers. These restrictions make data access and the
function call graph easier for tools to follow. Dereferencing must also remain
visible, rather than being hidden in macros or type definitions.

Function pointers can obscure which function executes at a call site, making it
harder to establish that recursion is absent. This connects back to the first
rule: the restrictions work together to preserve the ability to analyse the
program.

## Make Checking Routine

### 10. Build Without Warnings and Analyse Daily

[Enable the strictest compiler warnings from the start](https://www.youtube.com/watch?v=pZzjha-xHJs&t=449s)
and require a build with zero warnings. Run at least one static analyser daily,
preferably more than one, and resolve its warnings too.

Holzmann's recommendation includes rewriting code that confuses a tool even when
the developer believes its warning is mistaken. That encourages code whose
validity is easier to establish. Delaying analysis until release leaves the team
with a backlog of findings precisely when changes are hardest to make.

## A Pragmatic Application Beyond C

The rules were designed for critical C programs. Applying the same memory
restrictions literally to a Deno service would ignore the behaviour of its
managed runtime. Adopting a few related practices also does not establish
compliance with the original standard.

For [my TypeScript and Deno workflows](/posts/deno.html), I would translate the
underlying goals into explicit engineering choices:

- Bound retries, queue sizes, batch sizes and concurrent work.
- Keep functions focused and mutable state close to its use.
- Validate external data and handle failed operations deliberately.
- Express important internal assumptions as executable checks.
- Run type checking, linting and relevant tests throughout development.

The video extends deliberate result-discarding to TypeScript's `void`.
Discarding a promise's value
[does not handle its rejection](https://typescript-eslint.io/rules/no-floating-promises/#ignorevoid).
An asynchronous operation still needs a defined failure path.

These are adaptations for application development. Their value depends on
whether they address the system's actual failure modes and whether the team can
verify that they are followed.

## Conclusion

The Power of Ten makes a useful connection between the code we permit and the
properties we can check. Limits on control flow and resources improve
predictability. Small functions, narrow scope and explicit checks support
review. Continuous analysis makes the standard part of everyday development.

My main takeaway is to keep engineering rules short, justified and checkable.
The right constraints reduce the work needed to understand a system and provide
evidence that it behaves as intended.
