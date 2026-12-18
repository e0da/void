# Void

A game that starts with an empty world. The first schema covers starting that world and introducing a character.

```sh
mise trust
mise install
mise run bootstrap
mise run check
```

See the [outside-in topology and build sequence](docs/topology.md).

See [executable formal models](docs/formal-models.md) for state derivation, simulation composition, and Quint checks.

Use [repository verification](docs/verification.md) for the GitHub and local CI entry point.

## Saves and history

A save is a UTF-8 JSON document defined by [CUE](schema/save.cue). It contains a world ID, branch metadata, the branch's full ordered event history, and an optional snapshot. The two fixtures show [the initial void](fixtures/void.json) and [a fork where Ada appears](fixtures/character-fork.json).

- **Replay.** Start from an empty character map and apply events in array order using a pure reducer. Every input that affects the result must be recorded before it reaches the reducer. It never consults the clock, a model, or a random number generator.
- **Save and load.** Use the event history as the source of truth. Validate decoded JSON against the appropriate format version and check the history invariants below. For the first implementation, replay the full history on import and rebuild any snapshot. A storage adapter can later resume from a snapshot whose state and event prefix it has already verified.
- **Fork.** Choose an event on the source branch, copy the prefix through that event inclusive, and assign a new branch ID. Preserve the world ID and inherited event IDs. Record the source branch and the selected cursor in the new branch's metadata. The new branch can load independently of the source. Drop or rebuild any snapshot taken after the fork point.
- **Append.** Give each new event a unique ID. An event's position is one-based within its branch history. Two forks can have different events at the same position. A cursor records the position and event ID. When storage is added, append atomically against the expected branch head so an outdated model response cannot silently overwrite another turn.

The loader must check contiguous positions, unique event IDs, and valid cursor references in the included history. The reducer must reject a second introduction of the same character ID. When the source branch is available, the loader can also verify that the inherited prefix matches it. The current CUE check validates document shape and required fields. These cross-event and storage checks belong to the application.

## Model output and evolution

Model output enters the application as an untrusted proposal. The application validates it against the current state, then records the accepted facts as events. Replay uses those facts. When goals, locations, or game rules are introduced, give them typed event payloads and include any facts needed for future decisions in the state projection. Represent rules as data the application interprets deterministically.

The container, event encoding, and snapshot state each carry a version. Keep historical event decoders and convert older events into the reducer's current input at load time. Rebuild obsolete snapshots from the history. Preserve event IDs and positions across format migrations so that saved cursors retain their meaning.

CUE owns the persisted contract. When the TypeScript application is added, generate its wire types and runtime validators from that contract and check their agreement with CUE in `mise run check`. Keep the reducer independent of SvelteKit, Bun, storage, and the model provider.

## Runtime architecture

Use a functional core with a single writer per active branch. UI actions,
debugger commands, timers, and model responses enter through the same
application command handler. The handler decides which events to commit
against the current branch head. Pure reducers apply committed events.
Projections feed the UI and debugger. Effects observe committed work,
call external ports, and submit the results as new commands.

Keep the domain in TypeScript with no framework dependencies. Compose
reducers, command handlers, projections, and effect handlers as functions
at the application boundary. A standalone game runtime wires the application
to storage, model, clock, transport, and debugger adapters. It can run
headlessly under Bun or in a test harness with in-memory adapters.

SvelteKit provides the website. A browser client subscribes to plain-data
projections and sends commands through the game transport. A small 2D
renderer draws the scene from a projection. Svelte owns the page and the
renderer lifecycle, while the runtime owns game state and progression.

## Resumable checkpoints

A snapshot in a full save is a cache. A standalone checkpoint is a separate
artifact that can start a new branch without access to earlier events.
Its versioned state must contain everything the application needs to
decide its next transition:

- World data, including entity IDs, components, active rules, and rule versions.
- Logical time, scheduled actions, and simulation randomness state if the
  simulation uses randomness across turns.
- Pending work as data, including input, work ID, and completion status.
  An in-flight model call can be reissued on restore. A new runtime
  generation fences off responses from the prior runtime. A result that
  was already committed is part of the checkpoint state.
- The source world, branch, and cursor when known. A hand-authored checkpoint
  can omit source history and establish its own starting state.

A checkpoint plus subsequent events is enough to resume a branch. A full
history is still needed to inspect or fork at a point before that checkpoint.
Hydrate into a fresh branch by default so a debugger can rewind or experiment
while keeping the original branch available. Pause and step operate at
committed event-batch boundaries. Debug edits go through commands and produce
events so they survive save, replay, and fork.

The current CUE schema defines the full-history save. Add a distinct
checkpoint schema alongside it when implementing checkpoint hydration.
An import validates the encoding and state invariants before activating the
branch. Replay consumes recorded outcomes and suppresses effects. After
hydration, reconcile pending work before enabling effects for the live branch.

## Live debugger

Give the application a typed debugger port with a WebSocket adapter. The
port can enumerate sessions and branches, subscribe to state and event
streams, fetch a checkpoint, and submit run-control or domain commands.
A frontend panel and a backend CLI use the same protocol. Each subscription
starts with a consistent projection and cursor, then streams committed
updates. A reconnect resumes from the last cursor or receives a fresh
projection if the server cannot supply the intervening updates.

Use explicit commands for pause, resume, step, fork, hydrate, and state edits.
The application serializes them with ordinary game commands. Scope access
to a session and distinguish inspection from control. Inspect domain state,
projections, and effect metadata through the protocol. External credentials
stay inside adapters. The standalone game runtime hosts the socket adapter.
The website connects to it through a debugger client.

## Entities and storage

Start with stable entity IDs and typed component tables. A character name,
location, or goal belongs to its component. Relationships refer to entity
IDs, and an entity can participate in several systems through the components
it has. A movement system can query entities with position and movement
intent. Dialogue can use a different set of components. Introduce those
tables as gameplay needs them. The first character map already serves as
the initial component table.

Use ECS for composition where gameplay benefits from it. Keep event history,
branch metadata, and pending work explicit in the application model. Model
calls run as effects. Systems run at declared command or simulation-step
boundaries, with explicit ordering when two systems depend on each other.

Use JSON component maps for portable state. Add derived indexes for actual
queries, such as occupants by location. If profiling shows that a system
spends its time scanning large homogeneous tables, give that projection
columnar storage or typed arrays. Keep the save and debugger protocols
independent of that in-memory layout.

## Shared event bus and JSONL

Publish committed game events, command outcomes, effect lifecycle events,
debugger actions, and frontend telemetry through one typed bus. Frontend
producers publish through a transport adapter. The debugger socket subscribes
to the bus and uses the command port for control. A JSONL adapter writes
one envelope per line asynchronously so a slow log sink does not stall play.

Define the versioned envelope in CUE alongside the save contract. Keep
commonly queried fields at the top level: record ID, type, timestamp, producer,
run ID, and optional world ID, branch ID, correlation ID, and causation ID.
Use the correlation ID to follow a turn across the UI, model adapter, and
event store. Use the causation ID to link an outcome to its immediate trigger.
Include the branch position and domain event ID on committed events. Keep
type-specific fields in the payload. Debugger subscriptions and JSONL exports
use the same envelope.

Durably append game events before publishing them. Feed committed records
from a resumable store cursor so consumers can recover after a crash or
disconnect. Allow duplicate delivery and use the record ID for deduplication.
Replay uses branch position as its ordering. Timestamps describe when
observations happened across producers. Effects required for progression
resume from persisted work state, and telemetry uses a bounded buffer with
a drop count when the sink falls behind.

DuckDB can query rotated JSONL files directly. For example, given a
correlation ID from the debugger:

```sql
SELECT timestamp, producer, type, branchId, position, payload
FROM read_ndjson('logs/*.jsonl', union_by_name = true)
WHERE correlationId = 'turn-42'
ORDER BY timestamp, id;
```

## License

[MIT](LICENSE)
