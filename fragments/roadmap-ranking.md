Every run that adds work to ROADMAP.md ranks the whole roadmap. Its
order is the priority: `/conduct:next` builds the first section it can
start, so the position a run leaves a section in decides when it is
built (§spec:roadmap-ranking). ROADMAP.md records no rank, score or
date.

1. **Rank the sections.** Order them by these keys, each breaking ties
   in the one before:
   1. *Dependencies.* A section follows every section it depends on.
      governance-lint fails a `Depends on` that names a workstream
      listed below its dependent.
   2. *Security.* A section that closes a security finding
      `§spec:architecture` records as reachable gets its own section,
      ahead of every feature section.
   3. *Value.* Rank by the value REQUIREMENTS.md priorities give the
      section's outcome.
   4. *Unblocking.* Rank by how much later work the section unblocks.

   Ties keep their existing order, so a run that changes nothing moves
   nothing. Within a section, workstreams keep build-dependency order
   with the surface workstream last.
2. **Sweep the queue.** Read each queued workstream against the spec as
   it now stands. Retarget, merge or remove a workstream the change
   makes obsolete or wrong.
3. **List the changes in the PR body.**
   - Each reorder, retarget and removal, with its reason.
   - Each section newer work outranks, with one line on why and a
     recommendation to keep, promote or cut it.

   Cutting accepted work waits for the person. An unattended run keeps
   the section and lists it.
