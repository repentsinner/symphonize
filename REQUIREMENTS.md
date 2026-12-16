# symphonize — Requirements

## Problem statement §req:problem-statement

Symphonize targets technically-aware non-developers — people with
domain expertise and enough coding ability to build small projects,
but who don't naturally follow the lifecycle practices that make
larger projects succeed. Solo developers, product managers who code,
domain experts building tools for their teams.

Neither party in the loop manages the product. The domain expert holds
the knowledge that decides whether a solution is the right one, and has
no reason to have learned requirements practice — they came for their
own problem, not for a lifecycle. The coding agent is a strong developer
and a poor product manager: it accepts the first framing offered, scopes
to the corner of the problem it was handed, and produces working code
for a problem nobody finished describing.

The result is not bad code. It is code that solves a fragment, found to
be a fragment after it ships — horizontal plumbing that passes unit
tests and connects to nothing a user can see or verify.

Symphonize fills the process gap. It encodes software lifecycle best
practices as a command pipeline that agents follow, producing auditable
governance documents (requirements, spec, roadmap, changelog) and
shipping thin vertical slices of integrated, testable code.

Current solutions fall short because:

- AI coding agents don't self-organize into lifecycle stages
- Existing project management tools (Jira, Linear) are designed for
  human teams, not agent-driven execution
- Solo developers don't have the process knowledge to impose structure
  themselves — they need the tool to guide them

## Success criteria §req:success-criteria

- A user with no software lifecycle knowledge can run the pipeline
  from `/discover` through `/orchestrate` and produce PRs that ship
  integrated, testable features — not disconnected plumbing
- Every PR is reviewable: the user can exercise the feature from the
  product's visible surface using verification criteria written before
  implementation
- The governance docs stay current — they reflect the actual state of
  the project, not a snapshot from three weeks ago
- The project appears "active" to outside observers: issues get
  responses, PRs ship, releases land. No issue backlog piling up
  unprocessed
- A new contributor can read REQUIREMENTS.md, SPEC.md, and ROADMAP.md
  and understand what the project does, why, and what's left to build
  — without conversation history
- A problem statement carries an observable stopping condition before
  any workstream references it: the author states what "enough" looks
  like before the work is scoped

## User stories §req:user-stories

**As a solo developer,** I want to answer questions about my problem and
have the system guide me through requirements, architecture, and work
planning so that I can build something larger than I could coordinate
myself.

**As a product manager who codes,** I want the pipeline to carry the
requirements, planning and sequencing discipline for the agents, so that
my time goes to the decisions that need my judgment and the output
reflects my domain expertise, not the agent's defaults.

**As a project maintainer,** I want incoming issues to flow into my
governance docs so that I have one source of truth for planned work,
not a governance loop and a separate issue backlog that drift apart.

**As a project maintainer,** I want to run `/triage` and process the
issue backlog into actionable governance entries so that the project
stays active and responsive without requiring me to manually translate
every issue into spec sections and roadmap workstreams.

**As an issue submitter,** I want to file feedback through
`/feedback` or GitHub's issue form and receive a visible response
(comment, label, or closure) so that I know my input was received
and processed.

**As a PR reviewer,** I want verification criteria in the roadmap
so that I know exactly what to test when reviewing a PR, without
having to reverse-engineer the feature from the diff.

## Quality attributes §req:quality-attributes

**Velocity:** The pipeline should not buffer work. Issue triage,
planning, and execution should flow at a pace that matches the
project's development velocity. An issue filed this week should
be triaged this week — not next month.

**Approachability:** Users who don't know what "requirements" or
"architecture" are should still be able to use the pipeline. The
commands guide through conversation, not jargon. User-facing
language says "technical decisions" not "architecture."

**Proportionality:** Effort scales with risk. A typo fix doesn't
need a requirements interview. A new persistence layer does.
Commands apply backpressure proportional to the gap, not a fixed
ceremony for every change.

**Auditability:** A reader with no conversation history can
reconstruct the project's design intent from the governance docs.
Every spec section traces to a requirement; every workstream traces
to a spec section; every PR traces to a workstream, or to the spec
section it lands when that section ships as one PR.

**Safety (future):** When triage becomes automated (GitHub Action),
issue bodies are untrusted input. The system shall not leak secrets,
execute injected instructions, or process malicious payloads. For
now (interactive, human-in-the-loop), this is a noted constraint,
not an active requirement.

## Constraints §req:constraints

- **Agent Skills format** — workflows are Markdown files with frontmatter,
  packaged for Claude Code and Codex. No server, no database, no persistent
  state beyond files in the repo.
- **`gh` CLI as the GitHub interface** — authenticated `gh` handles
  issue reads, PR creation, and comments. No direct API calls.
- **Human-in-the-loop for now** — triage, planning, and review
  require human approval at each gate. Automation (GitHub Actions,
  scheduled agents) is a future evolution, not a launch requirement.
- **Single source of truth** — governance docs are authoritative.
  Issues are input, not a parallel work queue. Processed issues
  point to governance doc entries; governance docs don't duplicate
  issue content.
- **Issue templates as first filter** — structured forms (bug,
  feature, feedback) guide submitters to provide actionable detail
  at filing time, reducing triage effort. `/feedback` handles the
  Claude Code side; templates handle the GitHub web UI side.
- **Branch protection on the trunk** — work never lands on the trunk
  directly. Every change flows through a short-lived feature branch and a
  PR that CI gates, which is what makes a batch reviewable rather than
  merely finished (§spec:batch-delivery).
- **Trunk-based / GitHub Flow only** — symphonize works on a single
  integration trunk (the repository's default branch,
  §spec:integration-ref): short-lived feature branches fork from it and
  merge back. It is not a GitFlow or GitLab-Flow tool — it does not
  support long-lived `develop`/`staging`/`production` branches or the
  merge-forward promotion cascade. Modern promotion (dev→staging→prod)
  moves one immutable artifact through gated environments rather than
  merging code across long-lived branches, so that cascade is out of
  symphonize's grain. A non-`main` trunk works by setting that branch as
  the repository default. Teams committed to GitFlow/GitLab Flow should
  not adopt symphonize expecting it to honor those branch topologies.
  (§req:modular-adoption)

## Priorities §req:priorities

**Shall** (mandatory — the system does not ship without these):

- Pipeline produces integrated vertical slices, not horizontal
  plumbing (addressed in current release)
- Each command owns one deliverable and guides the user to the
  next step
- `/triage` processes issues into governance docs with human
  approval at each gate
- Verification criteria in ROADMAP.md so PRs are reviewable

**Should** (recommended — expected unless there's a justified reason to omit):

- `/review` for guided PR integration testing
- `/feedback` for structured issue submission from Claude Code
- Issue templates for GitHub web UI submissions
- Forward guidance ("run `/plan` next") at each pipeline boundary

**May** (permitted — included if resources allow):

- Automated triage via GitHub Action on issue creation
- Batch triage for processing multiple issues in one session
- Stale issue bot for auto-closing unresponsive `needs-info` issues
- Pipeline auto-chaining with human review gates between stages

## Modular adoption §req:modular-adoption

Symphonize bundles three separable capabilities in one plugin: curating
governance intent (`/discover`, `/plan`, `/roadmap`), dispatching
execution (`/next`, `/orchestrate`, `/review`, `/clean`), and the
conventions contract beneath both — the governance file formats, the
`§`-slug traceability grammar, the scaffolder that installs them, and the
CI workflow that enforces them.

Adopters need these separately:

- A team may want the conventions and their linting without symphonize's
  agent-swarm execution model, or the planning discipline without the
  dispatch machinery. The monolith forces all-or-nothing adoption.
- The conventions contract should serve as the one source of truth that
  symphonize, future symphonize components, and external adopters all
  consume. Holding it inside symphonize couples every adopter to
  symphonize's release cadence and full opinion.
- A contract and the linter that enforces it drift when they live apart.
  The enforcement workflow once validated numbered sections while the
  grammar had moved to slug-style headings, and nothing caught the
  divergence. The contract and its enforcement should share one version.

The conventions layer separates first, because every other component and
every adopter depends on it.

## Low-friction governance §req:low-friction-governance

The repository is the single source of truth for two kinds of artifact:
the governance documents (REQUIREMENTS, SPEC, ROADMAP) and the codebase.
They differ in nature, and that difference should shape how each lands in
the repository:

- Governance documents are **interpreted** — agents read them live, every
  turn, as instructions and context, re-read on each run like an
  interpreted language. Their correctness is whether they parse (slugs
  present, status lines valid, cross-references resolve) and whether an
  agent reads them coherently. They are verified just-in-time, by being
  read.
- Code is **compiled** — built, tested, and gated by CI ahead of time, so
  errors surface before it runs.

Today both land in the repository through the same heavy ceremony, which
is mis-calibrated for an interpreted artifact. Per-document changes
collide on a moving `main` — a ROADMAP change conflicted on GitHub during
PR #118 because main advanced under it; documents drift stale relative to
the repository's real state; and the tastemaking process (`discover`,
`plan`, `roadmap`) produces changes that fail to merge cleanly. The
maintainer pays twice: in wasted conflict-resolution, and in documents no
reader trusts to be current.

This friction is **frequent** — every governance change meets it — and
**expensive** — the merge churn plus the slow erosion of trust when
documents lag reality. The repository, not an agent's working memory, is
the durable source of truth; documents that go stale stop being
auditable. §req:quality-attributes

Success looks like:

- Governance changes land **correct by construction** — they parse, lint,
  and cross-resolve before they reach GitHub — so they seldom fail to
  merge.
- Governance documents stay **fresh**: the lag between the repository's
  real state and what the documents say stays small.
- A governance change meets far less friction than a code change, and
  rarely produces a PR that conflicts on GitHub.
- The effort required of a change is **proportional to its nature** — an
  interpreted document is judged by whether it parses and reads
  coherently, not held to the checks compiled code requires.
  §req:quality-attributes
- The contract CI enforces is verifiable **before the push**, not only
  after it. A contributor catches a dangling `§`-reference, a missing
  status line, or a malformed slug at edit time, rather than waiting on
  a CI round-trip for checks that are cheap to run locally. Local
  verification and CI enforce one contract — what passes locally
  predicts what passes in CI — so the two never drift. Surfaced by #115.
  §req:quality-attributes

CHANGELOG.md is out of scope: release-please generates it, so it is
neither authored by the tastemaking process nor interpreted as
instructions.

## Large-spec addressing §req:large-spec-addressing

**As a maintainer of a large specification,** I want every meaningful
unit of my governance documents to be individually addressable, and
those addresses to survive reorganization, so that I can adopt the
governance loop on a spec organized as chapters with topical
subsections — not only on a small, flat one.

The governance loop's traceability presumes every referenced unit has
a stable identity (§req:quality-attributes, auditability). In a large
spec organized as chapters with subsections, most cross-references
point at subsections, not whole chapters. When only top-level sections
carry identity, subsection references collapse to their parent and lose
precision: distinct subtopics of one chapter become indistinguishable,
and the traceability chain reads as coarser than the work it tracks.

Positional addressing compounds the problem. An address keyed to a
section's ordinal position breaks the moment a section is inserted,
removed, or reordered — renumbering churn that erodes the traceability
the loop depends on. Tooling keyed to the old positions then matches
nothing and reports success: a silent false green, the failure mode
§spec:notation-contract already guards against.

External adopters arrive with specifications already larger and more
deeply structured than symphonize's own (§req:modular-adoption). An
addressing scheme that implicitly assumes many small flat sections
forces those adopters to either flatten their documents or maintain
project-local tooling that duplicates what the governance contract
should own.

Success looks like:

- An adopter references any meaningful unit of a governance document,
  at any depth, and the reference resolves.
- A reference survives reorganization — promotion, demotion,
  reordering — without manual fix-up. The address means the same unit
  before and after the document is restructured.
- Cross-document validation catches a broken reference rather than
  letting it silently resolve to the wrong unit.

## Domain expertise capture §req:domain-expertise-capture

**As a domain expert without product-management training,** I want to
answer questions about my own field and get a coherent problem
description out of it, so that the eventual solution addresses the
problem I have rather than the corner of it I described first.

The knowledge that decides whether a solution is the right one belongs
to the expert. The practice that turns that knowledge into a reviewable
problem description belongs to product management, and the expert has no
reason to have learned it. Requiring them to learn slugs, modal verbs or
story formats before they can record what they know inverts the
exchange: the tool takes structure and hands back homework.

The interview carries the practice. It asks domain questions —
workflows, vocabulary, edge cases, failure modes, handoffs — and does
the product management around the answers. Its value concentrates in the
question the expert would not have volunteered, because an expert
describing a problem unprompted describes the part already in view.

Prose is the recorded form, and the form is load-bearing. Governance
files hold why a decision was made, what constrained it, and what was
rejected. Source code holds none of that, and a reader reconstructing
intent from code reconstructs a guess. Plain language is what a human
checks for internal coherence, which is what makes a problem description
arguable while argument is still cheap (§req:success-criteria).

**Agent legibility is a consequence, not a goal.** The same files orient
a coding agent cheaply, which is useful and costs nothing to keep. It
does not drive how they are written. Where a paragraph helps a human
understand the problem and costs an agent tokens to carry, the paragraph
stays.

### A problem is not ready without a stopping condition §req:stopping-condition-first

A problem statement admits a workstream only once it records what
"enough" looks like.

Attacking one corner of a problem space is not a failure of effort; it
is what happens when no one has said where the work ends. An unbounded
problem has no wrong answer, so the first plausible solution reads as
correct, and the distance between it and the real problem surfaces after
the code ships. Writing the stopping condition first is the cheapest
moment to find that the problem is larger than the corner in view.

- A problem statement carries an explicit stopping condition before any
  workstream references it.
- The stopping condition is observable: a reader can tell whether it has
  been reached without asking the author.
- A workstream referencing a problem that has no stopping condition is
  rejected, the same way an unresolved slug is rejected today.

## Unattended judgement §req:unattended-judgement

An unattended agent meets points no one settled, and today it has one
rule for all of them: make a conservative choice. "Conservative" has no
definition, so one run holds a whole workstream over a single risky step
while another ships a scheduled job that emails every customer at launch.
The record of what it decided is scattered across commit messages and
inconsistent PR headings, and a choice backed by a line in the spec reads
the same as a guess. Asking about everything fails the other way: nothing
finishes unattended. Reported in #244.

Enough when:

- A reviewer can tell, for every open point in an unattended PR, whether a
  named source in the project settled it or the agent chose.
- A choice that is cheap to change ships, marked provisional; a choice that
  is costly to undo (stored data, outside consumers, actions that leave the
  system, security) never ships as a guess.
- Holding one costly piece leaves the rest of the workstream finished.
- Every unresolved point appears once, in one place a reviewer reads before
  merging, with a recommendation and its alternative.

## Development principles §req:development-principles

Review keeps catching the same agent habits: guards for cases that never
happen, checks that guess at things the code cannot decide, invented
formats where a standard fits, re-derived copies of a tool's own verdict,
raw logs handed to a person as a safety gate, interface text that explains
the implementation, bugs left in code the batch already changed, and
dependencies pinned to stay green. The batch agent has no stated principle
against any of them, so each review rediscovers them. Reported in #238;
the failing-test and architecture principles already shipped.

Enough when:

- Each habit above has a stated principle the batch agent follows and the
  review gates judge against.
- A review finding can cite the principle a change breaks.
- Principles that conflict say which one governs.

## Deployment status §req:deployment-status

Nothing records whether a product has shipped, so agents guess, and they
guess "shipped". Greenfield code fills with compatibility shims, migration
paths, and deprecation cycles nobody needs. The opposite mistake follows
too: "shipped" stands in for "nothing may change", when a shipped product
often has surfaces free to change next to ones outside consumers rely on.
Reported in #239.

Enough when:

- Each project records whether it has shipped, and which surfaces outside
  consumers rely on, as a fact the user states once.
- Each feature knows, per surface it touches, whether that surface is free
  to change, changes with notice or migration, or is frozen.
- Compatibility scaffolding exists only where that record calls for it.
- The user corrects the record in one answer, not one question per surface.

## Decision-ready findings §req:decision-ready-findings

Review output describes mechanisms — a file, a function, a flag — to a
person deciding whether to merge, who often has not read the diff. Each
item has to be decoded before it can be acted on, and items that pose no
decision add noise. Reported in #237.

Enough when:

- Someone who has not read the diff knows, from each finding, what goes
  wrong, who is affected, and how badly.
- Every finding ends with the question it puts to the reader.
- A finding with no decision behind it is not reported.
- Resolved findings leave the list.

## Cleanup found along the way §req:cleanup-along-the-way

An agent working on one task finds dead code and is unsure whether to fold
the deletion into the task, defer it with a note, or add it to the
roadmap. A deferred deletion rots: the note drifts from the code, and
someone edits the condemned code without knowing it is dead.
Reported in #189.

Enough when:

- Dead code found during a task is gone by the end of that session, in a
  change reviewed separately from the task.
- Work that needs a decision or a design still reaches the roadmap.
- No roadmap entry or code comment records a pending pure deletion.

## Safe PR delivery §req:safe-pr-delivery

A PR opened ready for review can merge, through repository automation,
while the agent is still pushing fixes to it or while other reviewers are
still reading. A late push then lands on a closed branch, or the PR merges
without its companion changes. Reviewers drawn from the same model as the
author share its blind spots. Reported in #111 and #241.

Enough when:

- A PR becomes eligible to merge only once its branch is final and its
  checks pass.
- An agent never pushes to a PR that automation can merge mid-push.
- A project can choose a reviewer independent of the author's model.

## README for its reader §req:readme-for-its-reader

A README passes governance lint by heading structure alone. Written to
the contract, it either re-implements the repository — directory maps,
module rosters, protocol tables — or compresses into a reference card with
citations in the reader's path. Neither serves its actual reader: someone
deciding whether to use the project, or setting it up. Reported in #205
and #228.

Enough when:

- A README that lists what other documents own, or reads as a reference
  card, fails the contract even when its headings pass.
- The prose a README keeps explains the project to a person using it, not
  to one implementing it.
- Citations to governance documents sit where an implementer looks, out of
  a user's path, without producing permanent lint warnings.

## Whole-codebase review §req:whole-codebase-review

Every review in the pipeline reads one PR. Drift across features,
duplication, over-engineering, stale dependencies, and exploitable bugs in
code no recent PR touched are never looked at, and nothing turns such
findings into planned work. One reader covering every concern at once
favours whichever it read last and cannot check its own citations.
Reported in #243; the debt-paydown audits cover when audits run and where
their findings go.

Enough when:

- The whole codebase is reviewed for correctness, performance,
  architecture, maintainability, security, and dependency currency.
- Every finding cites code a second reader confirmed.
- Findings reach the roadmap or the next plan, ranked, without a person
  re-typing them.
- The review changes no product code.

## Review is not idle time §req:review-not-idle

An unattended loop stops once every remaining workstream depends on a PR
awaiting review, although each could start from that PR's branch. Review
is the bottleneck either way, but the loop leaves work undone that it could
have queued behind it. Reported in #252.

Enough when:

- A loop stops only when no remaining workstream can start from the trunk
  or from an open PR's branch.
- A PR built on another PR says so and merges after it.
- A stack stays shallow enough that a change to a parent does not ripple
  through more than a few children.

## Designed surfaces §req:designed-surfaces

Every batch ends at a visible surface, but nothing decides what that
surface looks like or says. A batch that touches the interface invents
visuals, missing states, and wording, and the reviewer finds out at PR
time, when changing it means rework. Internal names reach the screen
unchanged, and screens mocked as hand-written copies drift from the real
page. Reported in #242.

Enough when:

- Every screen a batch builds matches an approved design that covers all of
  its states.
- Interface words come from one glossary in the user's language.
- A screenshot change is approved only when its design changed, not when an
  approved change elsewhere caused it.
- Implementation builds to the approved design without redesigning it.

## Quality beyond architecture §req:quality-beyond-architecture

**As a domain expert building alone,** I want the system the agents build
to hold up in operation the way a team's would, so that I can keep adding
to it without first hiring the roles a team would have had.

The architecture baseline holds every project to structural principles
from its first commit, because an agent writes them in a few lines and a
retrofit costs a refactor (§spec:architecture-baseline). The same argument
covers qualities the pipeline says little or nothing about:

- **Failure handling:** what the system does when something it depends on
  is slow, absent or wrong, and when its input is malformed.
- **Operability:** whether someone can tell the system is healthy, find
  out why it failed, and recover it.
- **Runtime performance:** how the system behaves as load and data grow.
- **Dependencies:** which outside code the system runs, where that code
  came from, and how current it is.
- **Stored data:** how the shape of stored data changes over time, how
  long it is kept, and who may see it.
- **Outside consumers:** what counts as a breaking change to an interface
  others use, and how a consumer learns of one.
- **Test strategy:** which kinds of test cover which risks.
- **Accessibility:** whether people with disabilities can use the surfaces
  the system builds.

Project size used to excuse these. A small tool skipped them because the
effort cost more than the risk it removed. Two things have changed.
Writing code to a standard costs an agent little, so the effort side of
that trade has collapsed. And a user without engineering training now
ships alone a system that once took a team, without the operations,
release and architecture people who carried these concerns. Proportionality
(§req:quality-attributes) still scales effort with risk, but project size
no longer predicts risk.

Enough when:

- Each quality above has a baseline every project meets from its first
  commit, with a check that review or CI can run against a change.
- A user is asked about each quality in terms of what happens to them
  ("what happens if this is down for an hour?"), and their answer, or the
  default when they have none, is recorded.
- A project that needs more than a baseline, or accepts less, records why,
  and states the consequence of accepting less in the user's language.
- Each place an existing codebase falls short of a baseline reaches the
  same debt record as an architecture gap (§spec:debt-paydown).

## Hardening against automated attackers §req:automated-attackers

Attackers run agents too. Their agents scan every reachable system cheaply
and continuously, so a small or obscure project no longer goes unnoticed,
and the volume of automated probing keeps growing. The pipeline reviews
each change for security and threat-checks spec sections that touch
sensitive areas, which finds a weakness after it is written more often
than it prevents one.

The pipeline's own agents are a target as well. They read issue bodies,
dependency code and fetched pages, and any of these can carry instructions
an attacker wrote. The quality attributes record that risk for a future
automated triage (§req:quality-attributes, safety), but the agents read
untrusted text today.

Enough when:

- Every reachable project resists common automated attacks from its first
  release, whatever its size or audience.
- Each place a system accepts outside input, and each permission it holds,
  is listed where a reviewer can see it, and each permission is the least
  its feature needs.
- A dependency an agent adds exists under the name it claims, comes from
  the source it claims, and has no known vulnerability when it lands.
- An instruction found in text from outside the project, such as an issue
  body or a dependency's README, is treated as data: an agent acts on it
  only when a person or a project rule backs the action.

## Determinism as a stated need §req:determinism-need

An agent can produce a behavior two ways: write code once and run it, or
ask a model each time the behavior runs. Code gives the same answer for the
same input, can be tested before it ships, and costs nothing extra per run.
A model adapts to cases nobody wrote down, but its answer can vary between
runs and between releases, and each run costs time and money. As models get
cheaper, the second way becomes tempting for everything. Which way fits
depends on whether the user relies on repeated results, and discovery does
not ask them.

Enough when:

- Discovery asks, in the user's terms, whether the same input has to give
  the same result, and whether a past result has to be reproduced or
  explained later, and records the answer for each behavior where it
  matters.
- A behavior the user needs repeatable gives the same result for the same
  input, from one release to the next.
- Where the user accepts variation, the requirements say where, and what
  bounds it.

## Reusable parts leave the codebase §req:reusable-extraction

**As a domain expert building alone,** I want my codebase to keep
accepting new features at the cost of the early ones as it grows large, so
that one person can build and keep extending what used to need a team.

Splitting a codebase into packages before anything reuses them adds seams
that every change has to cross, and buys nothing. Leaving a reusable part
inside one project means the next project copies it, and the copies drift.
Both happen, because nothing in the pipeline notices when a part has
become reusable.

Enough when:

- A codebase many times its first size accepts a new feature at about the
  cost of an early one.
- A part that a second place uses, inside the project or in another of the
  user's projects, is proposed for extraction into its own package, and no
  part is extracted before a second place uses it.
- The user decides whether an extracted package is shared publicly or kept
  for their own projects, knowing what each costs to maintain.
- An extracted package has its own version, tests and releases, and the
  code that used it depends on the package instead of a copy.

## Humans steer, agents build §req:humans-steer-agents-build

**As a domain expert,** I want to work in requirements, specifications and
decisions about my domain, and leave the code, its history and its
delivery to the agents, so that my time goes where my knowledge is.

Some of the pipeline's practices assume a person reads the code: commits
sized for a human reviewer, PR bodies written for one, and review gates
that wait on one. As agents take full responsibility for the code, that
person moves to a higher level of abstraction, and practices aimed only at
a human code reader stop paying for themselves.

Other practices look human-facing and serve agents just as well. An agent
starts each session with no memory and a bounded context, like a new team
member every time, so small changes, a readable history and explicit
boundaries keep its work accurate. Release tooling reads the commit
history too. Agents working in parallel collide the way people do.

The person still answers for what the system does. A breach, lost data or
a message sent to every customer lands on them whether or not they read
the code, so decisions that are costly to undo stay theirs
(§req:unattended-judgement). When this need is met, the human-in-the-loop
constraint (§req:constraints) narrows to those decisions and to the
governance documents.

Enough when:

- A person directs the project, judges its progress and accepts its
  releases from the governance documents, decision prompts and the
  product's visible surface, without reading code or running version
  control.
- Every practice the pipeline keeps serves an agent, release tooling or
  the person steering; a practice whose only beneficiary was a person
  reviewing code is dropped.
- A decision that is costly to undo reaches the person before it ships, as
  a choice in their own terms with a recommendation.
- The person confirms a feature works from its observable behavior,
  through checks written before it was built.
- Agents working in parallel on one project do not overwrite or block each
  other's work.

## Review at human scale §req:review-at-human-scale

The pipeline opens one PR per batch and waits for a person to approve each
one. An unattended loop finishes dozens of batches a day, and each PR that
waits becomes the base of the next (§req:review-not-idle), so the work
arrives as deep stacks. No person can review, approve and land dozens of
PRs a day. In practice the maintainer and an agent pick the top of a stack,
retarget it at the trunk, and carry the lower PRs in with it: the person
accepts a feature, and the per-batch PRs are bookkeeping.

A batch is the right unit for agent work, because small changes keep agent
reviewers accurate and reverts clean. It is the wrong unit for a person,
whose question is whether the product behaves as asked
(§req:humans-steer-agents-build).

Enough when:

- A person reviews once per finished feature, however many batches the
  feature took.
- The review shows the feature's observable behavior with evidence that
  each item was checked, the decisions left open, and anything that is
  costly to undo, and a person can accept it without reading the diff.
- Each batch passes every mechanical gate and an independent review before
  it joins the feature.
- A change that is costly to undo (§req:unattended-judgement) reaches a
  person before it lands on the trunk.
- A day of unattended work leaves no stack of batch PRs waiting on each
  other for a person.

## Parts that hold their shape §req:hardened-seams

Symphonize does four jobs: the governance file conventions, shaping what
to build (requirements, spec, roadmap), running the build loop, and
advising how to build systems that stay easy to change. Only the
conventions have a boundary that something checks. The other three lean
on each other in ways nothing checks:

- The build loop relies on roadmap rules that exist only in the
  instructions for writing a roadmap. A change to how roadmaps are written
  can break the loop, and no check notices until a live run misbehaves.
- The build-practice advice exists only as copies pasted into the shaping
  and building instructions. Nobody can adopt it without the whole
  pipeline, though a project that never runs the pipeline needs it as
  much.
- Two parts change the same governance files, so a fault in either can
  leave a document in a state its owner never wrote.
- The copies for other agent runtimes are kept by hand, and they drifted
  from the source twice in one week before a person noticed.

Moving any part to its own repository (§req:reusable-extraction) today
would carry these hidden dependencies with it, and they would surface as
breakage in someone else's project. §req:modular-adoption

Enough when:

- A change inside one part needs no edit, rereading or retest of another
  part, unless it changes what that part offers the others.
- A PR that makes one part depend on another's internals fails CI, and
  the failure names the part and the dependency.
- An adopter can install any one part alone, including the build-practice
  advice for a project that runs none of the pipeline, and it works with
  no reference to a part they did not install.
- Each governance file, and each field in it, has one part that writes it.
- Every agent runtime symphonize supports receives each part with no copy
  a person keeps in step by hand.
- Moving a part to its own repository is a move of its files, with no
  rewrite of what they say.
- A different builder, such as another runtime's own goal loop or a
  person, can take a spec section and land it, with no change to the
  parts that shape the product or advise on practice.

## Measured value §req:measured-value

Symphonize adds steps to an agent's work: interviews, specs, plans,
gates. Each step costs tokens, time and a person's attention, and pays
off only if the result is better than the agent would produce alone.
Nobody knows today whether it is, for which part, or by how much. Agent
capability changes with each model release: a newer agent's own goal
loop already does much of what the build loop does. A part that helped
last quarter may now cost more than it returns, and nothing would show
it.

Enough when:

- For each part, the maintainer can see how much better a fixed set of
  projects turns out with it than without it, in features that work,
  regressions, cost, time and the person's attention.
- A project's later features are measured as well as the first, so a
  part that claims to keep a codebase easy to change can show it.
- The measurement runs again on each new model, and its results stay
  comparable across releases.
- When a part stops making a difference, the measurement says so before
  the maintainer has to guess.
- No part is graded by anything it can see while it works.

## Rebuildable from the documents §req:rebuildable-from-docs

The requirements and the spec are meant to say what the product does and
why. Once code lands, the spec has been cut down to save reading, and it
drifts from the code with nothing to notice. An agent then trusts the
code over the spec, and a person cannot tell which one describes the
intended product. A part cannot be rebuilt, ported to another stack, or
handed to another builder from the documents.

Enough when:

- A person or agent can rebuild any part from the requirements, the spec
  and the part's acceptance checks, and the rebuild passes those checks.
- A change to what the product does changes the documents in the same
  step, and a mismatch between documents and code is reported where it
  happens, with its location.
- Each requirement is met by some part of the spec, and each part of the
  spec serves a requirement.
- An edit to one part needs only the documents for that part and the
  parts they name, however large the product grows.

## Work in value order §req:value-ordered-work

**As the person steering a project,** I want the work queue ordered by
what each piece of work is worth now, so that the next thing built is the
most valuable thing that can start.

The queue grows as understanding grows. New work that joins the end of a
long queue waits behind older work, and some of that older work is what
the new understanding made obsolete or wrong. An agent that takes the
first item builds it anyway, and the person finds out when the PR
arrives. Work that newer work keeps outranking sinks, and nobody ever
decides to drop it.

Enough when:

- The next work an agent starts is the most valuable work whose
  prerequisites are done, by the priorities in the project's
  requirements.
- Adding work leaves the governance documents agreeing with each other:
  queued work that the change makes obsolete or wrong is retargeted,
  merged or removed in the same review.
- Queued work that newer work outranks reaches the person as a choice to
  keep, promote or drop it, with a recommendation.
- The person sees every reorder and removal, with its reason, in the
  review that makes it.
