## Purpose

Execute the next unblocked ROADMAP workstream and land it on its section's
branch, where one draft PR per ROADMAP section collects the section's batches
(§spec:section-delivery). Landing is the completion gate
(§spec:batch-delivery). If delivery fails, report the error and keep the
worktree for recovery.

## 1. Resolve context

1. Find the nearest ancestor with SPEC.md. Use it as the governance root.
   If none exists, use the repository root.
2. Read REQUIREMENTS.md, SPEC.md, ROADMAP.md, and the repository's AGENTS.md.
   Read root governance files too when the governance root is a package.
3. Resolve the integration trunk from `refs/remotes/origin/HEAD`. If it is
   absent, use `gh repo view --json defaultBranchRef`.
4. Run one loop per clone. Before any cleanup, create
   `symphonize-next.lock` in `git rev-parse --git-common-dir` without
   overwriting it. If it exists and the worktree it names is still in
   `git worktree list`, or it names none, stop and report that parallel
   loops need separate clones. Remove the lock on every exit.
5. Fetch origin. Check the current branch and working tree. Preserve user
   changes. Do not run this workflow in an unclean checkout unless a linked
   worktree can isolate all work.
6. Inspect `git worktree list` and remove only worktrees known to be complete.
   Do not assume Codex uses a fixed worktree directory or branch name.
7. Compare local work with remote and existing PRs before selecting a
   workstream. Do not redo a completed or in-progress workstream.

## 2. Select work

Find each section's branch: an open PR whose head ends in `/<section-slug>`
after the section's `§road:` slug. For a section with one, read ROADMAP.md
from that branch, which lists the workstreams still to land; skip a section
whose branch lists none, because it awaits review. Read the active ROADMAP
section. Select the next unattempted workstream whose
requirements are satisfied. If the user named a target, select it if it is
ready. Use the same vertical-slice and dependency rules in the roadmap.
If no ready work remains, report the blocker and stop.

## 3. Work in an isolated checkout

Create a linked git worktree and a conventional branch
`<type>/<scope>-<slug>` from the section branch when it exists, then merge
`origin/<trunk>` into it and resolve any conflict by hand. Without a section
branch, start from `origin/<trunk>`. Name the worktree after its branch, with `/`
replaced by `-`, at a path outside the user's main checkout.
If Codex subagents are available, delegate implementation to one subagent in
that worktree. Give it the selected workstream, governance context, and the
installed `codex-src/batch-agent.md` protocol. The subagent shall
implement and verify the work, commit, and return the branch; it shall not
open the PR. If subagents are unavailable, do those steps in the worktree
in this session. Never edit the user's main checkout to execute the batch.

The work shall reach a user-visible entry point. Run the existing checks for
changed behavior. Keep the branch's commits as the recovery source if the
agent stops or fails. Do not mark the workstream complete on agent return.

## 4. Review and deliver

Operate in the linked worktree. Confirm the branch has commits after its
merge commit or base, and inspect that diff. When the merge resolved a
conflict, also review the merge's combined diff (`git show --cc <merge>`):
the resolution is the one change in the merge the batch wrote. For source changes, do one
focused simplification review. Do a security review and a code review of the
diff. Fix every security finding and every code-review finding you judge
real; record a code-review finding you judge a false positive as an open
decision with the reason. Use available Codex review skills if present;
otherwise perform the reviews in this session. Run the relevant CI checks
again after fixes.

Remove the shipped workstream from ROADMAP.md and commit that change. Push
the batch's head to the section branch as a fast-forward, never forced,
creating `<type>/<section-slug>` on the section's first batch with a draft PR
against the resolved trunk. Rewrite the section PR's
title as a conventional commit typed by the section's highest-impact commit,
and its body: open decisions with recommendations, costly-to-undo first; the
section's Verify criteria; the workstreams landed; each batch's review and CI
results. After the section's last workstream, check each Verify criterion,
record the evidence, and mark the PR ready only when every criterion passed.
Do not report success until the section branch advanced and the PR records
the batch. Then delete the batch branch, unless its name equals the section
branch's, which carries the section PR. If the push or PR update fails, report the failure and worktree
path.

## 5. Record result

After the batch lands, append `- <workstream-slug>: <PR-URL>` to
`.symphonize-progress.local.md` at the governance root. Report the PR URL,
verification results, and any skipped gate. Keep the worktree until the
branch has been delivered and its state is safe to clean.
