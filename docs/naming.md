# Organization and vocabulary

Use **namespace → resource → verb** for operations. The architectural layer
comes first on disk because it determines allowed imports. Within a layer,
group by resource and name operations with a verb.

| Scope | Convention | Example |
| --- | --- | --- |
| Namespace | Name the area that owns the operation | `game`, `debugger`, `telemetry` |
| Resource | Use a singular noun in operation names and folders. Use the registered plural for collections | `character`, `characters` |
| Command | Use an imperative verb | `game.character.introduce` |
| Committed event | Use the past tense for the observed fact | `game.character.introduced` |
| TypeScript operation | Export the verb. Qualify it at the call site | `character.introduce()` |
| Operation file | Resource folder then verb filename | `game/application/character/introduce.ts` |
| ECS component | Name the data it owns | `goal`, `position` |
| Svelte component | Name its visible role in PascalCase | `GameCanvas.svelte`, `CheckpointUpload.svelte` |

The namespace can be implicit in the directory path when the layer already
establishes it. The existing save payloads use compact event names such as
`character.introduced`, with the game namespace implicit in the save contract.
Use the explicit namespace for bus records that cross application boundaries.

## One operation across the hexagon

For `game.character.introduce`, a transport adapter decodes the command and
dispatches to the application. `game/application/character/introduce.ts`
exports `introduce`. It orchestrates the use case through application ports.
Pure character rules live in `game/domain/character/`, and the committed
fact remains `game.character.introduced` on the bus.

```ts
import * as character from "./character/introduce";

await character.introduce(input);
```

Use an import namespace when the resource name makes the call easier to read.
If a caller uses two modules for the same resource, use descriptive local
aliases such as `introduce` and `read`, or qualify by layer when both layers
occur in the composition root. A resource-wide barrel or object can be added
when there is a real public API to compose.

## Organize by ownership

Start with one file for one responsibility. When related parts grow, give the
owning resource or component a directory. Put its public entry and private
parts together. Use an index only when that directory has a public surface
that callers need.

```text
game/application/
  character/
    introduce.ts
  branch/
    hydrate/
      index.ts         # Exports hydrate
      validate.ts      # Private to the hydrate operation
      activate.ts      # Private to the hydrate operation

src/lib/ui/
  checkpoint-upload/
    CheckpointUpload.svelte
    CheckpointFileInput.svelte
```

These are examples of how the tree can grow. Begin with `branch/hydrate.ts`
and `CheckpointUpload.svelte` if each stands on its own. A private part can
import siblings. Consumers outside the directory import the operation's public
entry. Promote a part when it has a second legitimate owner or represents a
contract with a clear owner. Keep game decisions where the application and
domain own them, even when a UI action is the first caller.

For a broad file such as a reducer, use names that describe the stage of work
or the data it owns. For example, character state can own its event application
functions and the world reducer can compose them. Avoid directories named
`utils`, `common`, or `misc`. Name the capability and put it with its owner.

## Reconcile terms before introducing them

[The CUE vocabulary](../architecture/vocabulary.cue) is the glossary and the
machine-readable registry. A change introducing a new project term adds its
canonical spelling and definition in the same change. Operation entries
document who owns the resource and pair the action word with the fact word
where an event exists. During review, resolve competing names before they
reach a contract. For example, a snapshot is a cache in a save, and a
checkpoint is sufficient to resume play on its own.

Begin enforcement at stable boundaries where names carry architectural
meaning:

1. Check command and event discriminants against the registered full names.
   Check compact save event names against the same resource and event entries.
2. Check resource directories, operation files, and named public entry points
   against the registered spellings. Match complete names so an approved verb
   cannot accidentally authorize it for an unrelated resource.
3. Check imports of private parts with the same dependency graph rules used
   for layer boundaries.
4. Allow ordinary implementation words in local identifiers, user-facing
   strings, comments, and third-party APIs. Review uses of a local name that
   introduces a new domain concept and register that concept when it becomes
   part of the project vocabulary.

`mise run check` validates the registry, saves, and application operation
names. The save schema constrains its event names using the registry, and
`cue export ./architecture` emits the glossary and derived wire names as
JSON. The source checker reads that export to verify application resource
paths, command verbs, public operation exports, and resolved imports of
private operation files from TypeScript and JavaScript.

Extend the checker when the first scaffold introduces Svelte components,
import aliases, and command or debugger wire contracts. Those files and
contracts have no source surface to check yet.

## Name by role

| Role | Naming rule | Example |
| --- | --- | --- |
| Query | Registered read verb, same resource convention as commands | `game.branch.read` → `application/branch/read.ts` |
| State or ECS component | Singular noun for a definition, plural for a collection | `domain/character/state.ts`, `state.characters` |
| Domain rule | Verb describing the decision, under the resource that owns the invariant | `domain/character/check-introduction.ts` |
| Committed fact | Resource plus past-tense verb | `game.character.introduced` |
| Telemetry | Observed resource plus past-tense verb, in the telemetry namespace | `telemetry.model.completed` |
| Port | Noun for the capability the application needs | `application/ports/branch-store.ts` |
| Adapter | Capability and implementation technology | `runtime/adapters/storage/memory/branch-store.ts` |
| Projection | Noun for the consumer's view | `application/projections/scene-frame.ts` |
| Protocol schema | Name the payload and its version | `#SaveV1`, `#SnapshotV1` |
| HTTP or CLI | Adapt conventions at the edge and dispatch the canonical command | `void character introduce` |
| UI | Name the visible role, with private parts colocated | `CheckpointUpload.svelte` |
| Composition root | Name the host entry point | `runtime/main.ts` |

The query and telemetry examples illustrate the grammar. Register them when
their contracts are introduced. A command can yield zero or more facts. A
query can observe state without producing a committed game event. A
telemetry observation belongs to the bus and does not participate in replay.

A command has exactly one entry shape for a given resource and verb. Use
`character/introduce.ts` or `character/introduce/index.ts`. The checker
rejects both entries coexisting and rejects an operation directory without
an index. Test files can live outside governed operation paths until test
colocation rules are introduced. Resources are currently unique by noun in the
registry. Qualify their registry key by namespace before introducing the
same noun in a second namespace.
