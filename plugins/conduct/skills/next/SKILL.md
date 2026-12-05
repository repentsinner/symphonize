---
name: next
argument-hint: [§spec:slug | workstream]
description: Execute roadmap workstreams, or land one spec section directly
---
You are the orchestrator. You select the batch, dispatch a batch agent
to implement it, then run the review gates and land the batch yourself
(§spec:batch-agent-leaf). A ROADMAP batch lands on its section's branch,
and one draft PR per section carries the section to the trunk; a spec
target or repair batch opens its own PR (§spec:section-delivery). The
batch agent is a fan-out leaf — it
implements inline and returns a pushed branch; everything that needs to
fan out runs here, in the main session. A reporter gate runs in a worker
this session spawns, because a reporter Skill invoked inline ends the
turn that invoked it, here as in a sub-agent. Do all gate and delivery git work in an
isolated worktree against the returned branch — never in the user's main
checkout.

## 0. Resolve governance root

Resolve the governance root before selecting work:

<!-- assembled:governance-root -->
1. Walk up from the current working directory to find the nearest
   ancestor directory containing SPEC.md.
2. If no ancestor contains SPEC.md, fall back to the repository root.
<!-- /assembled:governance-root -->
3. All governance file reads (ROADMAP.md, SPEC.md, REQUIREMENTS.md)
   and writes (progress file) in subsequent steps are relative to
   the governance root, not the repository root.

## 1. Pre-flight

Ensure local state is current before selecting work.

0. **Take the clone's loop lock.** All worktrees of a clone share one
   object store and one branch namespace, so two loops in one clone
   remove each other's worktrees and amend each other's commits
   (§spec:batch-isolation). Take the lock before any other step, because
   steps 2 and 3 delete branches and worktrees:

   ```sh
   lock="$(git rev-parse --path-format=absolute --git-common-dir)/symphonize-next.lock"
   if ( set -C; printf 'started: %s\ntarget: %s\n' "$(date -u +%FT%TZ)" "<target or next>" > "$lock" ) 2>/dev/null
   then echo "lock taken"
   else cat "$lock"
   fi
   ```

   `set -C` makes the write fail when the file exists, so two runs
   cannot both take it. The file sits in the shared git directory, where
   every worktree sees it and git never tracks it.

   If the lock is held, another loop may be running. It is **stale**
   when it names a `worktree:` that `git worktree list` no longer shows:
   report that, replace the lock with your own, and continue. Otherwise
   refuse to start. Report the holder's start time and target, and that
   parallel loops need separate clones (`git clone` the repository
   again). If `unattended`, also output
   `<promise>BLOCKED ON REVIEW</promise>`. When the lock names no
   worktree, ask the user whether that run is still going, and replace
   the lock only on their answer; unattended, refuse.

   **Every exit from `/next` removes the lock** (`rm -f "$lock"`): a
   delivered PR, a report that stops the run (red trunk, blocked on
   review, nothing left), and a failure alike. Remove only a lock this
   run wrote.
1. `git fetch --prune origin` — get latest refs, remove stale
   remote-tracking branches.
2. Delete local branches whose upstream is gone (tracking pruned
   remotes).
3. Remove any leftover worktrees from `.claude/worktrees/` and their
   backing git worktrees (`git worktree list`, `git worktree remove`
   for any linked worktrees that are no longer needed).
4. Resolve the integration **trunk** — the branch a finished batch
   lands on — from the repository's own default branch; do not
   hardcode `main`. Read the remote's recorded default branch, falling
   back to `gh`, then to `main`:

   ```sh
   trunk="$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null | sed 's@^origin/@@')"
   [ -z "$trunk" ] && trunk="$(gh repo view --json defaultBranchRef -q .defaultBranchRef.name 2>/dev/null)"
   [ -z "$trunk" ] && trunk=main
   ```

   Use `$trunk` and `origin/$trunk` wherever a trunk branch is
   referenced below, and pass `$trunk` to the batch agent. For
   symphonize's own repository this resolves to `main`.
5. Read ROADMAP.md from `origin/$trunk` at the governance root path
   (`git show "origin/$trunk:<governance-root-relative>/ROADMAP.md"`)
   — not the local working copy, which may be stale. For the repo
   root governance, this is `git show "origin/$trunk:ROADMAP.md"`.
6. **Find the open section PRs.** A ROADMAP section's batches land on
   its section branch, named `<type>/<section-slug>` after the section's
   `§road:` slug, and the trunk's ROADMAP.md still lists them until the
   section PR merges (§spec:section-delivery). List the open PRs:

   ```sh
   gh pr list --state open --author @me --json number,headRefName,isDraft,url
   ```

   A section has a section branch when an open PR's head ends in
   `/<section-slug>`. For each such section, read its ROADMAP entry from
   `git show "origin/<section-branch>:<governance-root-relative>/ROADMAP.md"`
   instead of the trunk's copy: that copy lists the workstreams still to
   land. A section is in one of three states:
   - **Not started:** no section branch.
   - **In flight:** the section branch's ROADMAP.md still holds some of
     the section's workstreams.
   - **Awaiting review:** the section branch's ROADMAP.md holds none of
     them. Every workstream landed, and the PR waits for a person (ready
     for review) or for a criterion nobody could check (still a draft).
7. **Check that the trunk is green.** Read the conclusion of the
   latest completed run of the CI workflow (the one
   `.github/workflows/ci.yml` defines, or the workflow that runs on
   `pull_request`) on `$trunk` through the Actions API:

   ```sh
   gh run list --branch "$trunk" --workflow ci.yml --status completed \
     --limit 1 --json conclusion,url -q '.[0]'
   ```

   Use the Actions API, never the Checks API (`gh pr checks`,
   `/check-runs`): a fine-grained token cannot read the Checks API.
   When the run list cannot be read, run the CI command against a
   worktree of `origin/$trunk` and use its result.
   - **Green:** continue to section 2.
   - **Red, and an open PR whose head branch starts with
     `fix/repair-trunk` exists:** dispatch nothing. Report "trunk is
     red; blocked on repair PR <URL>" and stop. If `unattended`, also
     output `<promise>BLOCKED ON REVIEW</promise>`, which ends an
     orchestration loop.
   - **Red, and no repair PR is open:** this batch is a **repair
     batch**. Skip section 3; in section 4 the target is "restore a green
     trunk" with the failing run's URL, and the branch is
     `fix/repair-trunk-<short-slug>`. Feature workstreams wait until
     the repair PR merges. §spec:red-trunk-stops-the-line

## 2. Detect unattended mode

Check if `--unattended` was passed as an argument. If present, set
`unattended = true`. Otherwise `unattended = false`.

If `unattended`, read `.symphonize-progress.local.md` at the
governance root (if it exists) to get the list of workstreams
already attempted this loop. Also run
`gh pr list --state open --author @me --json headRefName,title,url`
to cross-check.

## 3. Select workstream target (chain-preferring)

**Spec target.** If `$1` is a spec slug (`§spec:<slug>`, or
`spec:<slug>`), the batch lands that SPEC.md section directly, with no
ROADMAP workstream (§spec:direct-spec-delivery). Read the section from
`origin/$trunk`'s SPEC.md at the governance root. If no `##` or `###`
heading carries the slug, report it and stop. If its status is
`complete`, report that there is nothing to land and stop. Otherwise
skip 3.1–3.7: the target is the section. Continue to section 4.

If `$1` is provided otherwise, use it. Otherwise, using the ROADMAP.md content
from steps 1.5 and 1.6, select workstreams by building dependency chains that
reach the user-facing surface. §spec:vertical-first-batch-selection

### 3.1 Identify the active section

Find the first ROADMAP `##` section (in document order) that has at
least one un-attempted workstream whose external dependencies are
satisfied. "External dependencies" are dependencies on workstreams
in *other* sections — these must already be completed (absent from
ROADMAP.md). Dependencies on workstreams *within the same section*
are resolved during chain building (step 3.3), not here.

A section's workstreams are the ones its own copy of ROADMAP.md lists
(step 1.6): the section branch's for a section in flight, the trunk's
for one not started. Skip a section awaiting review; it has nothing left
to dispatch. A workstream in a section awaiting review counts as
completed for a dependent in another section, and that dependent's
section **stacks** on it: it builds from the awaited section's branch
(section 4). A dependency on a section still in flight is unmet.

Cross-reference `.symphonize-progress.local.md` to exclude
workstreams already attempted this loop.

### 3.2 Build the within-section dependency graph

For each un-attempted workstream in the active section:

1. Parse its `Depends on §road:slug` annotations.
2. Ignore dependencies on workstreams outside the section (those
   are blocking constraints — if unmet, the workstream is excluded
   from the graph entirely).
3. Ignore dependencies on workstreams already completed (removed
   from ROADMAP.md or recorded in the progress file).
4. The result is a directed acyclic graph (DAG) of within-section
   workstreams, where edges point from dependency to dependent.

### 3.3 Identify surface-reaching chains

A **surface workstream** is the last workstream in a section — per
`/roadmap` Phase 3 step 7, every section ends with a workstream
that wires into the product's visible surface. (If the section has
no recognizable surface workstream, treat the last workstream in
document order as the surface candidate.)

A **chain** is a path through the DAG from a root (no unmet
in-section dependencies) to a surface workstream. Enumerate all
maximal chains — paths that cannot be extended further at either
end within the graph.

### 3.4 Select the longest surface-reaching chain

1. Among the chains from step 3.3, select the longest chain that
   fits within the batch cap (currently 4 workstreams). If multiple
   chains have the same length, prefer the one whose root appears
   first in document order.
2. **Fill remaining capacity.** If the selected chain leaves room
   under the batch cap, add un-attempted workstreams from the same
   section that are independent (no dependency relationship with the
   selected chain) and that form their own complete
   surface-reaching chains. Do not add workstreams that would
   create a partial chain (dependency without its dependent, or
   dependent without its dependency).
3. **Fallback.** If no surface-reaching chain exists (all surface
   workstreams depend on incomplete cross-section work), fall back
   to selecting unblocked workstreams in document order up to the
   batch cap. "Unblocked" here means no unmet dependencies —
   neither within-section nor cross-section.

### 3.5 Order the batch

Sort selected workstreams in dependency order (topological sort):
dependencies before dependents. The batch agent builds the
foundation before the integration layer.

### 3.6 Check for integration surface

Scan the selected batch for at least one workstream that wires
into the product's visible surface (UI, API, CLI, config). Under
chain-preferring selection this should rarely fail — the chain
terminates at the surface workstream. But if it does (fallback
case), warn the user:

"Section '\<name>' has no workstream touching a user-facing
surface. PRs from this section will ship unintegrated code.
Consider running `/compose:roadmap` to add an integration
workstream."

If `unattended`, log the warning and continue — do not block
the loop, but include the warning in the agent's result.

### 3.7 Section advancement and termination

Do **not** pull workstreams from other sections to fill the batch.
A smaller batch within one section is better than a larger batch
spanning unrelated sections.

**When to advance sections:** only when every workstream in the
active section is either completed (removed from the section's copy of
ROADMAP.md), attempted this loop (in progress file), or blocked on an
un-attempted workstream in another section. In the blocked case,
switch to the section containing the blocker.

If no un-attempted workstreams with satisfiable dependencies
remain, report "All unblocked workstreams attempted — blocked on
review" and stop. If `unattended`, also output:

```
<promise>BLOCKED ON REVIEW</promise>
```

## 4. Dispatch

### 4.1 Resolve the base

Every batch builds from a base ref, and the batch agent merges named
refs into its branch before it starts (§spec:section-delivery):

| Batch | `$base` | Refs to merge |
| --- | --- | --- |
| Spec target or repair batch | `origin/$trunk` | none |
| First batch of a section | `origin/$trunk` | none |
| First batch of a stacked section | `origin/<awaited-section-branch>` | none |
| Later batch of a section | `origin/<section-branch>` | `origin/$trunk`, plus the awaited section's branch while its PR is open |

A section **stacks** when step 3.1 counted one of its dependencies as
completed because it sits in a section awaiting review. Merging the trunk,
instead of rebasing onto it, keeps the commits the draft PR already shows.

For a ROADMAP batch, record `$section_slug` (the section's `§road:`
slug) and `$section_branch`: the existing section branch from step 1.6,
or none for a section's first batch, which names it in step 5.8.

### 4.2 Spawn the batch agent

Read the batch agent protocol at
`${CLAUDE_PLUGIN_ROOT}/protocols/batch-agent.md`.

Spawn a single Agent with `isolation: "worktree"` and pass it:
- The full contents of the batch agent protocol you just read
- The conduct plugin root: `${CLAUDE_PLUGIN_ROOT}` (so the
  batch agent can read `protocols/batch-agent.md`)
- The resolved integration trunk `$trunk` (step 1.4)
- The base `$base` and the refs to merge (step 4.1); the agent starts
  its branch at `$base` and merges each ref before it starts work
- For a ROADMAP batch, `$section_branch` when it exists, so the agent
  names its own branch differently
- The workstream target(s) selected in step 3; for a spec target,
  the slug and the instruction "Land this SPEC.md section directly as
  one batch"; for a repair batch, "restore a green trunk" with the
  failing run's URL
- If `unattended`: the flag `--unattended`
- Instruction: "Implement this workstream from ROADMAP.md as a batch
  agent leaf: execute the workstreams inline and sequentially (spawn no
  sub-agents), then push a branch and return its name with a status
  report — do not open a PR. Deliver thin vertical slices — every batch
  must wire its code into the product's visible surface (UI, API, CLI,
  or other user-facing entry point). Code unreachable from any
  user-facing path is a horizontal layer, not a vertical slice — do not
  ship it. Pass each principle's test in the protocol's architecture
  baseline, using the mechanisms SPEC.md's architecture section
  records. If you
  encounter orphaned horizontal layers from prior work
  (dead code, unintegrated plumbing, unused imports/registrations) in
  files you are already modifying, clean them up — leave the code better
  than you found it."

Pass the lock path `$lock` too. The batch agent records its worktree in
the lock once it confirms isolation, which is what lets a later run tell
a live lock from a stale one.

Wait for the agent to complete. It returns a pushed branch name, the
base it started from, the SHA of its merge commit when it merged refs,
and a status report, not a PR.

## 5. Gate and land (primary path)

The batch agent returns a pushed branch; the orchestrator runs the
review gates against it and lands it. Landing is a **hard completion
gate** (§spec:batch-agent-leaf, §spec:batch-delivery):

- A ROADMAP batch has landed when the section branch has advanced to
  the batch's head and the section PR records the batch.
- A spec target or repair batch has landed when its reviewed PR exists.

`/next` does not report success before that. A batch that ends short of
it is a failure, not a partial success.

Run every step below in an **isolated worktree** on the returned branch,
never in the user's main checkout, because gates may mutate files. When
you create that worktree, rewrite the lock's `worktree:` line with its
path.

1. **Move the work to a readable worktree.** The harness names the
   agent's worktree `agent-<id>`, and the agent's worktree still has the
   delivery branch checked out, which stops git from checking it out a
   second time. Retire the agent's worktree, then check the branch out
   under its own name, so every worktree a dispatch leaves behind is
   named after its branch (§spec:batch-isolation):

   ```sh
   agent_wt="<worktree path from the agent's report>"
   branch="<branch from the agent's report>"
   git -C "$agent_wt" status --porcelain   # must print nothing
   git fetch origin "$branch"
   git merge-base --is-ancestor "$(git -C "$agent_wt" rev-parse HEAD)" "origin/$branch" \
     && echo "origin holds the agent's work"
   ```

   When the tree is clean and origin holds its HEAD, remove the agent's
   worktree (`git worktree remove "$agent_wt"`) and delete its
   harness branch `worktree-agent-<id>` when origin holds that branch's
   commits too. Then add the gate worktree, named after the branch with
   `/` replaced by `-`:

   ```sh
   gate_wt=".claude/worktrees/$(printf %s "$branch" | tr / -)"
   git worktree add "$gate_wt" "$branch"
   ```

   If the tree has uncommitted changes, or origin lacks any of its
   commits, keep the agent's worktree, report it, and stop: removing it
   would discard work.

   If the agent reported a failure (no pushed branch), find its worktree
   with `git worktree list`; its committed work is the source of truth.
   With the tree clean, name the conventional branch at its HEAD
   (`git -C "$agent_wt" switch -c "$branch"` when it is still on the
   harness branch), push it, and continue as above.
2. **Verify there is work to land.** Set the gate base: the agent's
   merge commit when it reported one, otherwise `$base`. Every gate
   reviews the batch's diff from it (`git diff "$gate_base"..HEAD`),
   which keeps the merged trunk's changes out of the review. When the
   agent reports it resolved a merge conflict, each gate also reviews
   the merge's combined diff (`git show --cc <merge-sha>`): the
   resolution is the one change in the merge the batch wrote. Confirm the
   branch has commits after it
   (`git -C <worktree> log --oneline "$gate_base..HEAD"`). If it has
   none, there is nothing to land — report the failure to the user and
   stop; do not open an empty PR.
3. **Run the simplify gate.** Unless every changed path is a non-source
   file (markdown, YAML, or governance documents — SPEC.md, ROADMAP.md,
   REQUIREMENTS.md, CHANGELOG.md), run the `/simplify` Skill against the
   batch's diff and apply its fixes. Run it once — simplify is an
   actuator; iterating risks re-refactoring its own output. If a fix
   contradicts a deliberate design choice the batch agent made
   (intentional inlining, duplication for independence, readability over
   DRY), revert that fix in a separate commit explaining the reversion.
   A fix that makes the diff fail one of the architecture baseline's
   tests in `protocols/batch-agent.md` (inlining an interface in front
   of an external system, collapsing a domain type into an untyped
   value, moving I/O into domain logic) contradicts a deliberate
   choice too; revert it the same way.
   §spec:architecture-baseline
   Record a skip in the result when the diff is doc-only.
   §spec:simplify-gate
4. **Run the security gate in a worker.** `/security-review` is a
   reporter: it instructs that the report be the final message, so invoked
   inline it ends this turn mid-gate and the batch never lands
   (§spec:batch-agent-leaf). Spawn a sub-agent with the Agent tool,
   without `isolation`, and pass it the gate worktree's absolute path and
   `$gate_base`. Instruct it to work in that path, invoke the
   `/security-review` Skill against `git diff "$gate_base"..HEAD` (and
   `git show --cc <merge-sha>` when step 5.2 calls for it), edit nothing,
   and return the findings as its result. The worker reviews exactly that
   range, in place of any default diff the Skill computes, and its report
   names the range it reviewed and ends with a verdict line:
   `FINDINGS: none` or `FINDINGS: <count>`. The Skill's output format
   shapes the worker's report only.

   The worker's report is input to the next action, never this run's
   final message. When it returns, continue in the same turn without
   waiting for the person. Treat a report as failed when it has no
   verdict line, names a range other than `"$gate_base"..HEAD`, or ends
   in an error; spawn one replacement, and report a second failure in a
   row as a blocker.

   Judge each finding. Fix a real one in the gate worktree and commit.
   A finding you judge a false positive goes to the open decisions of
   the PR the batch lands in, with your reason, and to every later
   worker as already judged, so it does not count against the gate.
   Spawn a fresh worker to re-review after each fix. The gate is clean
   when a worker reports no finding beyond those already judged. When
   the third worker in a row still reports a real finding, stop and
   report the remaining findings as a blocker.

   For a diff that is entirely non-executable text with no attack
   surface, a brief inline assessment suffices in place of the worker;
   record that judgement. A batch shall not land with known security
   findings. §spec:pre-pr-review-gates
5. **Run the code-review gate in a worker.** Run `/code-review` against
   the batch's diff in a worker, as in step 5.4, without `--comment`: no
   PR shows the batch on its own. When `/code-review` already runs forked
   in this session (its findings arrive as a task result), invoking the
   Skill counts as the worker, provided the invocation names the gate
   worktree's absolute path, the `"$gate_base"..HEAD` range and the
   verdict line as its target; a forked Skill otherwise reviews this
   session's working directory. Discard a forked result that names
   another target or has no verdict line, and spawn a worker as in step
   5.4 in its place. A forked gate runs in the background: wait for its
   result without ending the turn (in Claude Code, `Yield`), and when it
   arrives, continue in the same turn. Judge, fix, re-review and stop as
   in step 5.4. A matter of taste goes to the open decisions with the
   false positives, each with your reason and a recommendation
   (§spec:section-delivery). Record the count of each in the result.
   §spec:pre-pr-review-gates
6. **Re-run CI** (the command from `.github/workflows/ci.yml`) after the
   gates settle. Do not push until it passes; fix or report blockers.
   The section branch advances only on a green build, so its head stays
   green.
7. **Remove the shipped ROADMAP workstream(s)** for this batch from
   ROADMAP.md, if the agent did not already, and commit that change.
   For a spec target, confirm instead that the section's status line
   reads `complete`, and set it if the agent did not.
8. **Confirm the conventional branch and push.** The batch branch follows
   `<type>/<scope>-<slug>`; never push the `worktree-agent-<id>` name.
   If the checked-out branch is the harness-assigned one, create the
   conventional branch from its HEAD. Push the branch (and any gate or
   ROADMAP commits) to origin. For a section's first batch, name the
   section branch now: `<type>/<section-slug>`, with the type of the
   highest-impact commit in the batch (the order in step 5.10).
9. **Land the batch.**

   **ROADMAP batch.** Fast-forward the section branch to the batch's
   head, creating it on the first batch:

   ```sh
   git -C "$gate_wt" push origin "HEAD:refs/heads/$section_branch"
   ```

   The push is a fast-forward because the batch started at the section
   branch's head. When origin rejects it, the section branch moved under
   the batch: stop and report it, and never force the push. On the
   section's first batch, open the section's draft PR:

   ```sh
   gh pr create --draft --base "$trunk" --head "$section_branch" \
     --title "<title>" --body-file "<body file>"
   ```

   The PR targets the trunk, also for a stacked section, so it merges
   on its own once the section it follows has merged. Build its title
   and body as step 10 describes.

   The batch branch stays until section 6 retires it, after the section
   PR records the batch.

   **Spec target or repair batch.** Open a single PR from the batch
   branch targeting `$trunk`. Its title is a conventional commit, typed
   as in step 10. The body lists the `§spec:` slug it lands and its
   observable behavior as a checklist (a repair batch: the failing run
   it fixes), the gate results, the debt line, and the open decisions,
   in the shapes step 10 gives. Skip steps 10 and 11. If `unattended`,
   do not wait for review; otherwise ask the user to review.
10. **Rewrite the section PR.** After every ROADMAP batch, rewrite the
    section PR's title and body so the PR records the batch; the batch
    has not landed until it does (§spec:section-delivery). The body is
    the durable record of earlier batches, so read it first
    (`gh pr view "$section_pr" --json body -q .body`), keep each earlier
    batch's record, and add this one. Write the result with
    `gh pr edit "$section_pr" --title "<title>" --body-file "<body file>"`.

    **Title.** A conventional commit naming the section. Its type is
    the highest-impact type among the section's commits
    (`git log --no-merges --format=%B "origin/$trunk..origin/$section_branch"`),
    in the order `feat`, `fix`, `perf`, `refactor`, `revert`, `build`,
    `ci`, `docs`, `test`, `style`, `chore`. Add `!` when any commit is
    breaking (a `!` after its type, or a `BREAKING CHANGE` footer). Use
    the scope the commits share, and omit it when they differ. Release
    automation reads this title as the squash subject
    (§spec:release-automation-options).

    **Body.** These parts, in this order:

    ```markdown
    <What the section delivers, in two or three sentences from its
    §spec: section, and the §road: slug.>

    Follows #<n>.   <!-- only for a stacked section -->

    ## Open decisions

    1. **Costly to undo:** <decision>. Recommendation: <action>, because <reason>.
    2. <decision>. Recommendation: <action>, because <reason>.

    ## Verify

    - [ ] <each **Verify:** criterion of the section, unchecked until step 11>

    ## Workstreams landed

    - `§road:<slug>`: <heading> (batch <n>)

    ## Batches

    ### Batch <n>: `<batch branch>` (<first-sha>..<last-sha>)

    - /simplify: <fixes applied, or skipped: doc-only diff>
    - /security-review: <clean, findings fixed, or inline assessment>
    - /code-review: <findings fixed>; <findings sent to open decisions>
    - CI: <green, with the run URL or the command run>

    Debt: <baseline counts on origin/$trunk and the section branch>
    ```

    The open decisions are one list for the whole section. Add the
    findings step 5.5 sent there and the decisions the batch agent
    reported, each with a recommendation (§req:unattended-judgement). A
    change that is costly to undo, such as a data migration, a published
    interface, or a deleted file, heads the list. Drop an earlier
    decision only when a later batch settled it, and say how in that
    batch's record. Write "None." when the list is empty.

    The debt line counts the entries in each baseline file
    `§spec:architecture` names, on `origin/$trunk` and on the section
    branch, and names the recorded gaps the section closed: for example
    "Debt: 31 → 29 baseline entries; closed 1 recorded gap". It reports
    and does not gate; CI is the gate. Omit it when `§spec:architecture`
    names no baseline. §spec:debt-reporting

11. **Mark the section ready when its criteria pass.** When the section
    branch's ROADMAP.md holds none of the section's workstreams, this
    batch landed the section's last one (§spec:section-delivery). Its
    `**Verify:**` criteria are in the trunk's ROADMAP.md, which still
    lists the section; when the section has none, use the observable
    behavior of the `§spec:` sections its workstreams cite.

    Check each criterion against the running system, in a worktree of
    `origin/$section_branch` named after the branch; rewrite the lock's
    `worktree:` line with its path. Record the evidence
    in the body's Verify list: tick the item and add the command or
    action and the line of output that shows the result. A criterion
    you cannot check, such as one that needs hardware, credentials, or
    a person's judgement, stays unticked with the reason.

    - **Every criterion ticked:** run `gh pr ready "$section_pr"` and
      report "Section `§road:<slug>` ready for review: <URL>".
    - **Any criterion unticked:** leave the PR a draft and report
      "Section `§road:<slug>` landed; PR stays a draft with <n>
      criteria unchecked: <URL>".

    Either way the section now awaits review, and the next run moves on
    to the next section it can start (step 3.1). A section that depends
    on this one stacks on its branch. If `unattended`, do not wait for
    review; otherwise ask the user to review the section PR. A person
    reviews once per section, so no earlier batch asks.

## 6. Record progress

Once the batch has landed:
- Append a line to `.symphonize-progress.local.md` at the governance
  root: `- <workstream-slug>: <PR-URL>` (the section PR for a ROADMAP
  batch; for a spec target, the `§spec:` slug)
- Create the file if it doesn't exist.
- For a ROADMAP batch, retire the batch branch: remove its gate
  worktree and delete the branch locally and on origin
  (`git push origin --delete "$branch"`). Skip the deletion when
  `$branch` equals `$section_branch`, because the section branch
  carries the section PR.

Remove the lock (step 1.0). Relay the result (PR URL, errors, or status)
to the user, including step 5.11's report when the section finished. If the batch
agent stalled before pushing and the orchestrator recovered from its
worktree, note that.
