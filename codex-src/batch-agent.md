# Codex batch implementation protocol

Work only in the linked worktree assigned by the dispatch workflow. Before
any git command, confirm from git that the current directory is a linked
worktree (`git rev-parse --git-dir` differs from `--git-common-dir`), that
the branch is not the trunk, and that the tree is clean. If any check fails,
stop and report it; never reset, check out, or amend in a tree you do not
own, and never discard uncommitted changes. Read
REQUIREMENTS.md, SPEC.md, ROADMAP.md, and AGENTS.md before editing. Select only
the assigned workstream. Implement a thin vertical slice that reaches a
user-visible entry point. Preserve unrelated user changes.

Run the repository's existing checks for changed behavior. Add a focused test
when it protects a real boundary or failure. Review the diff for correctness
and security. Commit only the assigned work with a Conventional Commit. Return
the worktree path, branch, commit, checks, and any blocker. Do not open a PR;
the dispatch workflow owns the final review and PR delivery gate.
