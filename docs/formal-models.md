# What Void can model

CUE constrains the shape of a save, event, or request. Quint constrains what
can happen across a sequence of requests and what must follow from the
committed facts. A record can pass CUE and still describe an impossible
transition, such as submitting an interaction after its branch was restored.

Run the executable scenarios and the finite-state checks from the repo:

```sh
mise run model:test
mise run model:verify
```

TLC verification uses Java. The models constrain their inputs and initial
states explicitly. They describe the architecture in miniature. The actual
TypeScript reducer, storage adapter, pathfinder, codecs, and model provider
will need conformance checks against these behaviors.

## Derive state and views

```mermaid
flowchart LR
    Seed["Genesis or standalone checkpoint"] --> Fold["Fold committed events in cursor order"]
    Tail["Committed event suffix"] --> Fold
    Fold --> State["Canonical state"]
    State --> Scene["Scene projection"]
    State --> Agent["Actor-scoped observation"]
    State --> Debug["Debugger view"]
    State --> Decide["Pure system proposals"]
    Decide --> Resolve["Resolve at one branch boundary"]
    Resolve --> Tail
```

For a reducer `evolve`, define
`state = fold(evolve, seed, committedEvents)`. A checkpoint stores a seed
at some cursor. Splitting the history there and folding only its suffix
should produce the same state and, at that cursor, the same pure views.
A view has no independent authority. Caches can carry their source cursor
so consumers can tell whether the cache corresponds to a requested version.

A standalone checkpoint defines the start state of a new branch. Include
anything the reducer and command handler need to continue, such as
controller ownership, open interactions, and pending work. The seed need
not contain its ancestors, renderer data, or an editable browser draft.
Projections of the same canonical state can have different scopes. An
actor observation should eventually satisfy an information-flow property:
world changes outside that actor's knowledge should not change its view.

## Let simulations propose and resolve

Systems read a common committed snapshot and propose candidate changes.
A resolver checks those changes in a stable order against tentative state
and produces one committed event batch. A movement proposal and a wall
placement can both be valid while a cell is empty. Accepting both from the
old snapshot lets a wall and a character occupy the same cell. Rechecking
the second proposal against the first tentative change prevents that
outcome. The model gives movement priority to make the policy executable.
The operating game can choose a different priority explicitly.

This single boundary also defines when reactions become eligible. In the
model, a speech system cannot use a newly reached door until the next
tick because it generated its proposals from the same starting snapshot.
If gameplay needs move-and-talk in one tick, make it one composed action
or introduce named stages with defined inputs and order. Independent
changes can eventually be parallelized where their effects commute and
their combined result preserves invariants.

For separate simulations, start with the same proof obligation at the
boundary. Given commits from two simulations, what state does each read,
what messages can cross, and who decides what happens if both claim a
shared resource? Model transfer of one entity between two locations
before giving simulations separate writers. A single owner and an atomic
transfer may remove the need for a cross-simulation protocol.

## Executable experiments

| Model | What it checks | What it tells us |
| --- | --- | --- |
| [History](../models/history.qnt) | Folded history equals live state and checkpoint plus tail. Forks advance independently. | Store facts and an optional resume seed. Guard append with an expected head. |
| [Composition](../models/composition.qnt) | Derived views agree with replay. Move and wall placement cannot both occupy the cell. Speech requires arrival. | Systems can share a commit boundary and use a single conflict policy. |
| [Interaction](../models/interaction.qnt) | One open opportunity, current generation, invalid draft retry, and repeat submission. | Represent the opportunity directly. Derive form visibility from it. |
| [Run control](../models/run_control.qnt) | One pending result, receipt while paused, one progression batch per step, and input handoff. | Separate receipt from effect application. Represent the step grant in run mode. |
| [Movement](../models/movement.qnt) | Humans and macros use one movement operation. Stable tie-breaking and a blocked first route. | Store the objective and any necessary script progress. A derived path can be a cache if replanning has deterministic semantics. |

Deliberate mutations exposed three boundary errors. Keeping an opportunity
open after moving away violated the interaction invariant. Allowing model
replies without matching their work generation admitted an invalid ready
result. Removing the expected-head guard let a stale result commit to an
advanced branch in the fork scenario. The composition mutation applied
both proposals against the original snapshot and admitted overlapping
occupancy.

## Other questions worth modeling

| Question | CUE surface | Quint property |
| --- | --- | --- |
| Can a hidden character leak through an agent observation? | Visibility and observation fields | Changing only hidden facts leaves the projected view equal |
| Can two actors reserve or take the same unique object? | Entity IDs, inventory and reservation events | One owner at a time, conservation across pickup and transfer |
| Can two systems be reordered or run in parallel? | System inputs and proposal shapes | Disjoint effects commute. Shared claims preserve an explicit invariant. |
| Can two independently advancing simulations exchange an entity safely? | Transfer identity, source, destination, and outcome | An entity has one authoritative location or is in an explicit transit state |
| Can invalid model-authored rules stall the simulation? | Typed conditions, actions, rule versions, and evaluation budget | Rule firing terminates within a bound and produces permitted facts |
| Can replay reproduce an interaction after a crash? | Event envelopes, work IDs, checkpoints | Receipt, retry, and hydration converge on one accepted outcome |
| Can observation subscribers recover after drops? | Record ID and cursor | A projection from snapshot plus a deduplicated committed tail equals a fresh view |
| Can we shrink a checkpoint? | State version and seed fields | States that encode to the same checkpoint have equivalent future behavior for the same accepted inputs |

Some of those are relational properties. Model two copies starting with
different hidden facts, or two executions that apply independent events in
opposite orders, and compare the observations. For runtime conformance,
turn short Quint traces into fixtures with expected event batches and views.
That gives us a way to check the actual application using the same examples.

## Findings from the second pass

- **Actor views need their own revision.** The relational observation model
  compares two histories with the same visible facts and different hidden
  events. Exposing the global branch cursor distinguishes them. Give the
  actor a local revision or opaque view token and keep the authoritative
  cursor on the server and debugger side. Menu entries, error details,
  timing, and request routing also need review as observation channels.
  The model covers the view fields, not timing or transport behavior.
- **Treat bus notices as wake-ups.** The subscription model catches up by
  reading the next committed record from history. Dropped, duplicate, and
  out-of-order notices cannot advance its cursor. A staged projection
  carries its own cursor and cannot overwrite a newer view. Use a startup
  read and periodic catch-up so recovery does not require another notice.
  Bounded JSONL telemetry remains asynchronous.
- **Bind an expected head to its branch.** A fork can initially share its
  source's head event ID. The history model now submits a source token
  against the fork and verifies rejection. Use a world and branch address in
  the production protocol. The model has only one world.
- **Separate durable receipt from application.** The run-control model
  retains a ready result across hydration. To implement that behavior, put
  ready results in a durable inbox and include them in checkpoints.
  Accepting a receipt may happen while paused. Consuming it and committing
  its simulation effects must be atomic. Waiting work can be reissued
  under the restored generation, while a stored ready result can be applied
  without a second model call. The model represents these states without
  implementing storage.
- **Keep context explicit.** The [context design](contexts.md) defines
  nested defaults separately from world identity and capabilities. The
  transfer model demonstrates the stale-arrival case that a coordinator
  must handle if worlds eventually have separate writers.

The shared-cell model's fixed conflict priority establishes occupancy
safety. It does not establish fairness. If lower-priority systems can
repeatedly lose, add a fairness property and a bounded arbitration policy
when the workload calls for it.
