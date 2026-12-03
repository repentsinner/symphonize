---
name: plan
argument-hint: [task or feature area]
description: Technical decisions — explore design options and produce SPEC.md sections
---
## 0. Resolve governance root

Resolve the governance root before reading or writing governance files:

<!-- assembled:governance-root -->
1. Walk up from the current working directory to find the nearest
   ancestor directory containing SPEC.md.
2. If no ancestor contains SPEC.md, fall back to the repository root.
<!-- /assembled:governance-root -->
3. All governance file reads and writes in subsequent steps are
   relative to the governance root, not the repository root.

When the governance root is not the repository root (package-level
governance), read root SPEC.md and root REQUIREMENTS.md as upstream
context. Root spec provides system-level architectural decisions and
cross-cutting constraints that package-level specs refine. Do not
modify root files — they are read-only context.

## Responsibility

`/plan` owns **SPEC.md** — the solution-space document that describes
what the system does and why. It takes requirements (from
REQUIREMENTS.md or the user directly) and produces spec sections with
architecture rationale, design decisions, and tradeoffs.

`/plan` does not write ROADMAP.md. Workstream decomposition is
`/roadmap`'s job. `/plan` produces the spec that `/roadmap`
reads.

```
/discover → REQUIREMENTS.md → /plan → SPEC.md → /roadmap → ROADMAP.md → /next
```

Each command reads upstream deliverables but writes exactly one.

## Slicing principle

Design for **thin vertical slices**, not horizontal layers. Every
spec section should describe a capability that is observable from
the product's user-facing surface (UI, API, CLI, config). A spec
section that describes only internal plumbing ("the system has a
caching layer") without connecting it to a user-observable behavior
will produce horizontal workstreams that ship dead code.

Slicing sets the order of delivery, and the code inside a slice
still has boundaries. A thin slice passes from domain logic through
an interface and its adapter to reach its surface, so it meets the
architecture baseline (§spec:architecture-baseline) like any other
code.

References: Cockburn, *Crystal Clear* (2004) — walking skeleton;
Wake, "INVEST in Good Stories" (2003) — the "V" is Valuable;
Cockburn, "Elephant Carpaccio" exercise — thin vertical slicing.

## Prose style

Every governance document this command writes is held to one standard.
The scaffolded Vale style enforces the mechanical half; the rest is
judgement.

<!-- assembled:prose-style -->
**Modal verbs, in requirements.** `shall` marks a requirement, `should` a
recommendation, `may` permission (IEEE SA Standards Style Manual). That
manual deprecates `must` and `will` only *for stating requirements*; it
permits `must` for an unavoidable situation and `will` for a statement
of fact. A linter cannot tell those uses apart by their words, so a
requirement takes a form it can recognize: in REQUIREMENTS.md, state
each requirement as a list item. The scaffolded style flags `must` and
`will` in those list items as errors, and narrative, rationale and
problem statements keep IEEE's allowance.

SPEC.md is declarative and carries no modal rules. Describe what the
system does ("the hook searches the plugin cache"), not what it shall
do; obligation belongs in REQUIREMENTS.md. Prefer rephrasing to
substitution everywhere: "the adopter re-maps each header" beats "the
adopter shall re-map each header" where nothing is required.

**Omit needless words.** Cut adverbs, qualifiers and hedges — `very`,
`really`, `basically`, `simply`, `just`. One idea per sentence. Prefer
the concrete noun and the active verb: "returns null", not "may
potentially result in an empty value."

**Filler phrases fail the linter.** `it should be noted that`, `in order
to` (use "to"), `due to the fact that` (use "because"), `it is important
to note`, `at this point in time`, `for the purpose of`.

**One term per concept.** Pick one of check / verify / confirm /
validate, one of config / settings, and hold it for the whole document.
Terseness rules cannot catch synonym rotation — every one of those words
is equally short.

**Condition before command.** "If the build fails, read the log" — not
the reverse.

**No self-evident commentary.** Do not assert that something is novel,
important or interesting. If it is, the reader notices.

These rules derive from Strunk & White, *The Elements of Style* —
Rule 17, "omit needless words"; the Google Developer Documentation
Style Guide (<https://developers.google.com/style>) — tone, voice and
conciseness; Gernot Heiser, "Notes on Writing"
(<https://gernot-heiser.org/style-guide.html>) — gainful compression
and passive-voice limits; and the IEEE SA Standards Style Manual —
modal verbs.
<!-- /assembled:prose-style -->

## Spec format

SPEC.md is declarative: it describes the desired end state of the system,
not the steps to reach it. Read a spec as "the system is X" — not "do X."
After implementation, every statement in the spec should still read as a
true description of the running system.

Rules:

- State the problem first: what fails or is missing for the end user.
- Write declaratively. Describe what the system does, not what to change.
  "The API returns 404 for unknown IDs" — not "Add a 404 response for
  unknown IDs."
- Each section shall answer "why" — what decision was made and what
  constraint drove it. If the rationale is missing, the section is
  incomplete.
- When wrapping or integrating an external system, reference it — don't
  re-spec it. Document only deviations, scope boundaries, and decisions
  specific to this project.
- Write each criterion as a list item stating observable behavior in
  the present tense: "the system returns…" or "when X, the system does
  Y." Model after EARS for structure, but drop its `shall`: SPEC.md is
  declarative, and obligation belongs in REQUIREMENTS.md. Don't force
  every line into rigid templates.
- Criteria stay valid after implementation. If a criterion becomes
  nonsensical once the work is complete, it belongs in a commit message,
  not a spec.
- No implementation details. The spec survives if you swap the underlying
  mechanism.
- The spec shall be sufficient to reconstruct the project's design intent.
  A reader with no conversation history should understand what was built
  and why.
- Each `##` section shall carry a bare status line immediately after the
  heading (before body content):
  `*Status: not started | in progress | complete*`
  No additional detail (PR numbers, dates, descriptions) on the status
  line. Update status when work begins and when it merges. CI validates
  placement and values via governance-lint.
- Headings use slug-style `##` (unnumbered). `## Plugin commands` not
  `## 1. Plugin commands`. Each `##` heading carries a `§spec:slug`
  suffix (title then slug), and cites `§req:` sources inline. A heading
  deeper than `##` may carry a `§spec:slug` suffix; it is required only
  to make that heading referenceable.

Reference: Alistair Mavin et al., "EARS (Easy Approach to Requirements
Syntax)" (2009).

### Spec compression

Write every section compressed. The contract below applies when a
section is written, before any implementation. A section states the
decision, its rationale, and observable behavior, and cites the source
that owns any external values: a protocol, a vendor's documentation, a
standard. The implementer re-derives those values from the cited source,
and the batch agent researches the detail it needs. Detail transcribed
into a section has no reader, and it reads as settled intent by the
time anyone removes it.

When a section reaches `complete`, run the contract again. That pass
removes detail implementation made redundant, so the section documents
the running system and records its design rationale.

<!-- assembled:spec-compression -->
**Retain** — design rationale (constraints, tradeoffs, rejected
alternatives), expensive to reconstruct and the thing that prevents
re-litigation; observable behavior a reviewer can check against the
running system; state machines and transition tables; cross-references
to other sections.

**Remove** — wire formats, protocol tables and command byte values
(point to the protocol's own documentation); algorithm pseudocode and
step-by-step detail (the code owns *how*, the spec owns *what* and
*why*); edge cases obvious from the implementation or its tests;
`shall` language that restates what the code does without adding
rationale.

**Heuristic** — cover a paragraph with your thumb. If the section's
design intent survives, cut it. If the *why* disappears, keep it.
<!-- /assembled:spec-compression -->

## Phase 1: Check upstream

Before doing technical discovery, assess the state of requirements.
Apply backpressure proportional to the gap — fill inline when
possible, recommend `/discover` when the gap is too large.

1. Create a planning worktree. Fetch origin and start from tip of
   main.
2. Read SPEC.md and ROADMAP.md at the governance root to understand
   current state. If operating on a package, also read root SPEC.md
   as upstream architectural context.
3. **Check REQUIREMENTS.md** (at the governance root).
   - **Absent:** assess the scope of the task. For a focused feature
     addition, capture the highlights inline — ask 3-4 key questions
     (who uses this, what problem does it solve, what does success
     look like) and proceed. For a greenfield product or a large
     feature set, recommend `/discover` — the gap is too large to
     patch inline. If the user declines, clarify requirements
     directly and proceed.
   - **Thin:** flag specific gaps (missing success criteria, vague
     user stories, no constraints). Fill them with targeted questions
     during this conversation. Don't bounce the user to `/discover`
     for a few missing paragraphs.
   - **Adequate:** proceed.

## Phase 2: Technical discovery

Explore the solution space with the user. `/discover` captured
*what* users need (domain discovery). This phase determines *how*
the system should satisfy those needs (technical discovery). The
two co-evolve — feasibility insights may reshape requirements, and
constraints from requirements narrow the architecture.

Invest design effort proportional to risk. A new button on an
existing screen needs no architecture discussion. A new persistence
layer, a protocol change, or a non-functional requirement (latency,
offline support, multi-tenancy) does.

4. Explore the codebase to understand where the work lands —
   affected files, existing patterns, existing architecture,
   integration points. Use agents to parallelize exploration where
   useful.

### Architecture baseline

Every spec, greenfield or brownfield, starts from this baseline.
The principles and their tests apply to every project and do not
depend on the product's expected size. The mechanism behind each
principle is the user's choice. §spec:architecture-baseline

<!-- assembled:architecture-baseline -->
The architecture baseline is eight principles every project meets from
its first commit, whatever its expected size. They share one root: draw
each module boundary around a decision likely to change, so a change to
that decision stays inside one module (Parnas, "On the Criteria To Be
Used in Decomposing Systems into Modules", 1972). Following them costs
a few lines when code is written; retrofitting them costs a refactor.

Each principle carries an observable **test**, and the test is what
review checks. The **mechanism** that passes the test is the project's
choice, recorded in its `§spec:architecture` section. When the section
records no choice for a principle, the default mechanism applies.

1. **Separate policy from mechanism.** Domain rules live apart from
   I/O, frameworks, protocols, and storage, because the two change for
   different reasons.
   - Test: domain modules import no I/O, framework, or vendor SDK module.
   - Default: a core package for domain rules and an adapters package
     for everything that touches the outside world.
2. **Point dependencies at what changes least.** Volatile code depends
   on stable code. Where the domain needs something from outside, it
   declares the interface and outer code implements it.
   - Test: the import graph has no edge from the core to an adapter or
     an entry point, checked in CI.
   - Default: a dependency checker contract (import-linter for Python,
     dependency-cruiser for TypeScript); review where the language has
     no checker.
3. **Make boundaries explicit and replaceable.** Each external system
   sits behind one interface, so a test or a new vendor substitutes an
   implementation without editing the code that calls it.
   - Test: each external system is reached through one interface, and a
     test substitutes a fake for it.
   - Default: a port interface the core owns, one adapter per external
     system, one fake per port for tests.
4. **Isolate side effects.** Time, randomness, I/O, and mutable state
   stay at the edges, so domain logic is deterministic.
   - Test: domain logic runs in tests on plain values, with no fake
     clock, network, or filesystem.
   - Default: functional core, imperative shell.
5. **Make the domain explicit.** Domain concepts carry names from the
   domain's vocabulary, and types encode their invariants, so invalid
   states fail to construct.
   - Test: domain values cross module boundaries as named types;
     untyped maps, tuples, and raw wire strings stop at the adapter.
   - Default: immutable records (dataclass, struct, record) validated
     at construction.
6. **Keep one source of truth per fact.** Each fact is stored once and
   each invariant is enforced at one point; derived values are computed.
   - Test: no derived value is stored beside its source, and each
     invariant has one enforcing site.
   - Default: computed properties or memoized selectors over source
     state.
7. **Group by reason to change.** Code that changes together lives
   together, and each group exposes as little as possible to the others.
   - Test: a change to one domain concept touches one module group.
   - Default: packages per domain concept, each with a small public
     surface.
8. **Wire dependencies explicitly, at the edge.** Components receive
   their dependencies; one place at the entry point builds and connects
   them.
   - Test: no module holds mutable state at import time, and no
     component reaches a singleton through an import.
   - Default: constructor injection from one composition root per entry
     point.

Heavier patterns are mechanisms for the same principles, chosen only
when a spec section names the constraint that requires them: bounded
contexts (7, for several domain vocabularies or teams), aggregates (6,
for invariants across concurrent writers), CQRS (1 and 6, for read
models that diverge from the write model), and event sourcing (6, for
audit or temporal queries).

Structure that a principle's test requires is not speculative
abstraction: a port in front of an external system, a domain type, and a
composition root stay. An interface with one implementation and no
external system behind it is still speculative.
<!-- /assembled:architecture-baseline -->

Record how the project meets the baseline in a root SPEC.md section
`## Architecture §spec:architecture`:

- A table with one row per principle: the mechanism the project
  uses and how the test is enforced (a CI check or review).
- The entry points, each external system and the interface in
  front of it, and the domain types the core owns.
- Each checker the project runs, the CI step that runs it, and the
  path of its baseline of known violations (§spec:debt-ratchet).
- **Recorded gaps:** each place the code fails a principle's test
  where no checker baselines it, each open audit finding, and each
  skipped test with its reason. Each gap names its location and the
  consequence of leaving it, in plain language.

Choose mechanisms with the user once, when the section is first
written. Present the eight principles in plain language with the
default mechanism for each, recommend the defaults, and ask which
to change; a user with no preference accepts them. If `--unattended`,
record the defaults, or the mechanism the existing code already
uses where it passes the test. Ask again only when a later spec
section names a constraint that a different mechanism serves.
Extend the section as entry points and external systems are added;
feature sections cite it.

### Debt audit

Every run audits the codebase for architecture baseline failures and
security findings, and records each finding as a gap in
`§spec:architecture`. §spec:debt-audits

- **Scope.** Audit the whole repository when `§spec:architecture` is
  first written, and when ROADMAP.md has no sections left. Otherwise
  audit the code the new spec sections change. Use read-only agents
  to fan out a whole-repository audit.
- **Security.** A finding an attacker can reach goes to the user at
  once as a decision, with a recommendation; record it as a gap
  marked reachable, so `/roadmap` places its fix ahead of features.
- **First assessment.** When this run first writes
  `§spec:architecture` in a brownfield repository, summarize the
  largest gaps in chat as consequences, not principles: what each
  makes slow or fragile, and the paydown you recommend. For example:
  "The app reaches the database from 14 places, so each change to
  stored data risks breaking one of them. One batch puts that in one
  place." §spec:debt-reporting
- **Trend.** Every run states the number of baseline entries and
  recorded gaps, and the change since the previous run (read the
  previous counts from `git log` on SPEC.md and the baseline files).
- **Baselines grow only here.** Adding a checker or tightening a
  rule is the one change that adds baseline entries; say how many
  in the PR. §spec:debt-ratchet

### For brownfield projects (existing codebase)

5. **Assess existing architecture.** Identify the patterns already
   in use — layering strategy, state management, API shape, data
   flow. Where an existing pattern passes a principle's test, record
   it as that principle's mechanism and extend it. Where the code
   fails a test (I/O inside domain logic, untyped data crossing
   modules, module-level state, derived state stored twice), new
   code passes the test anyway, and `§spec:architecture` lists each
   failure so `/roadmap` schedules it as preparatory work
   (§spec:preparatory-refactoring). Copying a prototype's shape
   into new code is how a prototype becomes permanent. Any other divergence from the
   existing architecture needs a stated reason and user agreement.
6. **Identify constraints and risks.** What quality attributes
   does this feature stress (performance, security, reliability,
   accessibility)? What existing assumptions does it challenge?
   Where could it break what already works?

### For greenfield projects (new codebase)

5. **Propose architectural approach.** Write `§spec:architecture`
   for the baseline first, with the user's mechanism choices. Then,
   only where requirements name a constraint the defaults do not
   serve, propose a heavier mechanism or pattern on top of it and
   name the principle it serves. For each, state:
   - The pattern (e.g., layered, hexagonal, event-driven, pipes
     and filters)
   - Why it fits the requirements and constraints
   - What it trades off (complexity, flexibility, performance)
   - Rejected alternatives and why
6. **Discuss technology choices.** Database, framework, API style,
   auth strategy, hosting model — whatever the feature requires.
   Propose options grounded in the requirements. Push back on
   choices that conflict with stated constraints or quality
   attributes. The user decides; the agent informs.

### Security awareness

When a spec section touches authentication, authorization, PII,
payment, file uploads, external input, or cross-system
communication, do a lightweight threat check:

- What could an attacker do here? (Abuse cases)
- What data is exposed if this component is compromised? (Blast radius)
- What input does this accept from untrusted sources? (Attack surface)

This is not a full threat model — it's proportional awareness.
A new admin dashboard needs more scrutiny than a color picker.
Record security-relevant decisions in the spec section's rationale
("rate-limited because the endpoint accepts unauthenticated
requests"). `/discover` may have surfaced security constraints —
check REQUIREMENTS.md § constraints.

Reference: Shostack, *Threat Modeling* (2014) — abuse cases;
OWASP ASVS — verification levels proportional to risk.

### Correcting XY problems

When the user prescribes a mechanism ("add a Redis cache," "use
microservices"), ask: "What problem does this solve for you?"
Capture the need, evaluate whether the prescribed mechanism is the
best fit, and propose alternatives if it isn't. The user may be
right — but the rationale should be explicit in the spec, not
implicit in an unexamined assumption.

Reference: Nuseibeh, "Weaving Together Requirements and
Architectures" (2001) — Twin Peaks model; Cervantes & Kazman,
*Designing Software Architectures* (2016) — ADD 3.0; Fairbanks,
*Just Enough Software Architecture* (2010) — risk-driven design.

## Phase 3: Write spec sections

7. **Draft or update SPEC.md sections** (at the governance root). For each feature or
   capability, write a spec section with:
   - Observable behavior (what the system does, verifiable from the
     surface)
   - Design rationale (why this approach, what constraints drove it)
   - Alternatives considered and why they were rejected
   - Tradeoffs accepted
   - `§req:` citations when requirements informed the decision
   - Status line: `*Status: not started*`

   The spec owns the *what* and *why*. Implementation detail (the
   *how*) lives in the code. A spec section should survive if you
   swap the underlying mechanism.

8. **Identify integration surface per section.** Each spec section
   should describe behavior observable from the product's visible
   surface. If a section describes only internal plumbing, either
   connect it to a user-observable behavior or merge it into the
   section that consumes it.

   If `--unattended`, make reasonable architectural choices aligned
   with existing patterns and stated constraints. Document the
   rationale in the spec so the user can review it in the PR.

## Phase 4: Review and deliver

9. **Review architecture rationale.** Does every spec section answer
   "why"? Are tradeoffs stated? Would a new contributor understand
   the design intent without conversation history? Does
   `§spec:architecture` exist, record a mechanism for each
   principle, and name the interfaces each new section uses?
10. **Check vertical coverage.** For each spec section, can you
    describe a user-level test path? If not, the section is a
    horizontal concern — refactor it.
11. **Choose the delivery path per section.** A section lands
    directly when it fits one PR a reviewer can read in one sitting,
    no unfinished section has to land before it, and its observable
    behavior can be checked as written. Otherwise it goes through
    `/compose:roadmap`, as does any work the user wants run as an
    unattended `/conduct:orchestrate` loop. In the PR and in chat,
    name the next command for each section: "fits one PR: run
    `/conduct:next §spec:<slug>`" or "needs several PRs: run
    `/compose:roadmap`". §spec:direct-spec-delivery
12. Commit updated SPEC.md (at the governance root) to a branch,
    push, and open a PR. Review with the user before merging.

The task goals from the user are: $1
