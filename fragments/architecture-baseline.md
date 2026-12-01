The architecture baseline applies to every project from its first
commit, whatever its expected size. Each rule costs a few lines when
code is written and a refactor when it is retrofitted, so none of them
waits for a scaling trigger.

1. **Functional core, imperative shell.** Domain logic is pure
   functions over domain types. I/O, time, randomness, and process
   state live in a thin shell that calls the core.
2. **Ports at every I/O boundary.** The core reaches hardware, the
   network, a database, the filesystem, the clock, or a vendor SDK
   through an interface it owns. An adapter implements the interface,
   and tests substitute a fake adapter.
3. **Typed domain models.** Each domain concept has a named type
   (record, dataclass, struct). Untyped maps, tuples, and raw wire
   strings stop at the adapter.
4. **One composition root.** The entry point constructs every
   dependency and passes it in. Modules hold no mutable state at
   import time, and code reaches no singleton through an import.
5. **One source of truth per fact.** Derived values are computed from
   source state, memoized where the computation is expensive. A copy
   of derived state kept in sync by hand is a defect.
6. **Dependencies point inward.** Adapters and entry points import the
   core; the core imports neither. Where the language has a dependency
   checker (import-linter for Python, dependency-cruiser for
   TypeScript), a contract in CI enforces the direction.

The baseline is a floor. Bounded contexts, aggregates, domain events,
CQRS, and event sourcing sit above it: adopt one only when a spec
section names the constraint that requires it.

A port at an I/O boundary, a domain type, and a composition root are
baseline structure, so "no speculative abstraction" does not remove
them. An interface with one implementation and no I/O behind it is
still speculative.
