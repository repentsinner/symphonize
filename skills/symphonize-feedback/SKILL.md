---
name: symphonize-feedback
description: Report a bug or send feedback to the symphonize project as a GitHub issue, without changing files
---

# symphonize:feedback

Find the installed plugin root by walking up from this SKILL.md to the
nearest directory containing `.codex-plugin/plugin.json`. Read
`plugins/symphonize/skills/feedback/SKILL.md` there in full and follow its workflow. Treat the user's text
after this skill's name as the command arguments.

For an existing git project, inspect its branch, working tree, remote state,
and open PRs before changing files. If the remote is unavailable, report that
limit before a change that depends on it. Follow the project's AGENTS.md.

Apply these Codex adaptations to the source instructions:

- A reference to `/$symphonize:feedback` means this skill. Other
  `/<group>:<command>` references mean `$symphonize:<group>-<command>`.
- `$1` means the user's arguments. Resolve `${CLAUDE_PLUGIN_ROOT}` to the
  installed plugin root's `plugins/symphonize` directory. Resolve bundled
  scripts, templates, and protocols from that directory.
- Use Codex worktrees and subagents where available. Do not assume a
  `.claude/worktrees/` directory or a Claude-assigned branch name. Use
  `git worktree list` for discovery.
- The package has no automatic hook. Check repo state explicitly before
  changing an existing project. No `/goal` turn loop runs in Codex.

This skill reports problems and does not implement them. It changes no file
in the project, creates no worktree, and starts no subagent. Write the issue
draft to a temporary file outside the repository. This rule overrides the
instruction above to inspect repo state before changing files and the
adaptation that uses worktrees and subagents.
