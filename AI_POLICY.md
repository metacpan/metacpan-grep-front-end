# AI Policy

> **TL;DR**: AI tools assist our work at every stage. Humans remain in control of every decision,
> every review and every deployment.

## Overview

This document describes how artificial intelligence tools are used to maintain and develop
grep.metacpan.org. It tells contributors and users openly what role AI plays and, as important,
what role it does **not** play. We will update it as our practice changes.

## Our guiding principle

**AI assists. Humans decide.**

The maintainers stay fully responsible for every line of code that reaches grep.metacpan.org. AI
tools extend our capacity to review, research and improve; they do not replace human judgment,
expertise or accountability.

## How AI is used in this project

### 1. Code and issue analysis

AI tools help us understand incoming issues, pull requests and code changes:

- summarising issue reports and finding patterns across similar bugs;
- analysing diffs for problems, regressions or style drift;
- surfacing context from the code, the documentation and earlier discussions;
- flagging possible security concerns for a human to review.

This analysis is always input to a human decision, never a substitute for one.

### 2. Draft pull requests

AI may open draft pull requests as a starting point for a fix, a refactor or an improvement. These
drafts:

- are marked as AI-generated (an automated author or a note in the description);
- are a first pass only, never complete or correct without human review;
- may be reworked, rejected or replaced by a maintainer.

### 3. Human review of every pull request

**Every pull request, whether AI-drafted or human-written, is reviewed by a human maintainer before
it is merged.** During review, maintainers may use AI to explain a change, propose an alternative,
research an edge case or rewrite a section. The maintainer's judgment always wins; an AI answer is
input to verify, not a conclusion to accept.

### 4. Tests and defect detection

AI helps us improve the test suite: it suggests edge cases and failure modes, finds coverage gaps
and helps reproduce reported bugs. Maintainers review every suggested test before it is committed.

### 5. Security review

AI tools help find common vulnerability patterns (injection, missing output escaping, insecure
defaults), dependencies with known CVEs and code paths that need a closer look. A human maintainer
verifies every AI security finding before acting on it, and security reports follow
[SECURITY.md](SECURITY.md).

## What AI does not do

| ❌ AI does not… | ✅ A human maintainer does… |
|---|---|
| Approve or merge pull requests | Review and decide on every pull request |
| Deploy grep.metacpan.org | Merge to `master`, which deploys |
| Make architectural decisions | Own design and direction |
| Close issues on its own | Assess and answer every issue |
| Publish security advisories | Confirm, fix and disclose vulnerabilities |
| Speak for the project | Communicate on behalf of the project |

## Deployment

A merge to `master` deploys grep.metacpan.org through the MetaCPAN container pipeline. Only a human
maintainer merges, so only a human maintainer deploys.

## Contributors who use AI

You are welcome to use AI tools for your contribution. You remain its author: read, test and
understand every line you submit, say in the pull request when AI wrote a material part of it, and
make sure you have the right to contribute it under the project licence.

## Attribution and transparency

When AI played a material role in a pull request, we note it in the description. We never treat AI
as the author of a contribution: the maintainer who reviewed and merged it takes responsibility.

## Questions and feedback

If you have a question about our use of AI, or a concern about a specific change, please open an
issue. We are committed to being open about our process.

*Last updated: 2026-12-13.*
