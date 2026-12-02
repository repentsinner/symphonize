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
