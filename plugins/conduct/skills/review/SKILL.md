---
name: review
argument-hint: [PR number or URL]
description: Integrate a PR — resolve conflicts and check the branch out into a worktree for testing
---

## Responsibility

`/review` is the integration/merge half of PR review: it answers
"are we building it right" at the mechanical level — getting a PR
from `/next` or `/orchestrate` into a state where it can land. It
resolves conflicts with the integration trunk, rebases, and checks
the branch out into its own worktree so the user (or the taste half of review) can
exercise it.

The correctness/taste half — summarizing changes against the spec
and guiding verification against the roadmap `**Verify:**` criteria —
lives in `/compose:review`. Run this half to land the branch; run
the compose half to judge whether the change is correct.

> This command holds only the integration/merge responsibilities and
> ships in the conduct plugin as `/conduct:review`. The
> correctness/taste half ships in compose as `/compose:review`.

```
/next → PR → /review (merge) + /compose:review (taste) → merge → /clean
```

## Steps

1. **Identify the PR.** If `$1` is provided, use it (number or
   URL). Otherwise, list open PRs (`gh pr list --state open
   --author @me`) and ask the user which one to review.

2. **Check the PR out into its own worktree.** Every step that touches
   the branch runs there, so the user's main checkout keeps its branch
   and its uncommitted changes (§spec:batch-isolation). Reuse the
   worktree that already holds the branch, such as the one
   `/conduct:next` left after delivery; otherwise add one named after
   the branch, with `/` replaced by `-`:

   ```sh
   branch="$(gh pr view <number> --json headRefName -q .headRefName)"
   root="$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")"
   wt="$(git worktree list --porcelain | awk -v b="refs/heads/$branch" '
     /^worktree /{p=substr($0,10)} $0=="branch "b{print p; exit}')"
   if [ -z "$wt" ]; then
     wt="$root/.claude/worktrees/$(printf %s "$branch" | tr / -)"
     git worktree add -q --detach "$wt" && (cd "$wt" && gh pr checkout <number>)
   fi
   echo "$wt"
   ```

   `gh pr checkout` runs inside the new worktree, so it handles a PR
   from a fork the same way it does in a normal checkout. If a reused
   worktree has uncommitted changes, report them and stop before step 3;
   they belong to whoever left them.

3. **Resolve conflicts.** Resolve the integration trunk from the
   repository's own default branch (do not hardcode `main`):

   ```sh
   trunk="$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null | sed 's@^origin/@@')"
   [ -z "$trunk" ] && trunk="$(gh repo view --json defaultBranchRef -q .defaultBranchRef.name 2>/dev/null)"
   [ -z "$trunk" ] && trunk=main
   ```

   Check if the PR has merge conflicts with `origin/$trunk`. If so, in
   `$wt`, rebase onto `origin/$trunk`, resolve conflicts, and
   force-push. Warn the user before force-pushing. For symphonize's own
   repository the trunk resolves to `main`.

4. **Hand off to verification.** Print the worktree path, so the user
   can `cd` there to run the application and test. Once the branch is
   checked out clean and conflict-free, the taste half (`/compose:review`)
   summarizes the changes and guides the user through the
   roadmap verification criteria.

## What /review does NOT do

- Does not summarize changes against the spec or extract
  verification criteria — that's `/compose:review`'s taste half
- Does not approve or merge the PR — that's the user's decision
- Does not run automated tests — CI handles that
- Does not switch the user's main checkout — the branch lives in its
  own worktree
- Does not modify code — if fixes are needed, the user decides
  whether to fix inline or send back to `/next`

The PR to review is: $1
