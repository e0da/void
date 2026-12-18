# Void topology

## Start at the screen

| Actor | What they do | What the system owes them |
| --- | --- | --- |
| Player | Open the void, introduce a character, advance a turn | An empty scene, then a visible character, then a consequence they can see |
| Developer | Inspect a turn, pause, step, edit, fork, hydrate | A live state view, correlated events, and repeatable experiments |
| Character | Form a goal and attempt an action | A bounded description of what they know and a way to propose what happens next |

Use SvelteKit for pages, layout, and website controls. Mount a small 2D
renderer through a browser adapter. The renderer receives a plain-data scene
projection and exposes a mount and teardown lifecycle. The player advances
turns explicitly.
The first scenario is a character who seeks shelter. The model can propose a
goal and an action. If an accepted action needs a place the world lacks, a
world proposal can supply it. Application rules decide whether it becomes part
of the world and whether the character can act on it. The shelter scenario
gives us a concrete path through the system while keeping goals and outcomes
in data.

See [code layout and import boundaries](code-layout.md) for the directory map and static checks.

See [contexts and nested worlds](contexts.md) for scope, identity, and transfer.

## System topology

```mermaid
flowchart LR
    Player["Player"] --> Site["SvelteKit website"]
    Site --> Client["Browser game client"]
    Client --> Scene["2D renderer"]
    Developer["Developer"] --> Debug["Debugger panel or CLI"]

    subgraph Runtime["Standalone game runtime"]
        GameAPI["Game transport"]
        Socket["Debugger WebSocket"]
        Commands["Branch command handler"]
        Domain["Pure domain functions"]
        Feed["Committed event feed"]
        Bus["Typed event bus"]
        Views["Player and debugger projections"]
        Effects["Pending-work runner"]
        Restore["Save, checkpoint, and fork service"]
        Contracts["CUE-derived codecs"]

        GameAPI --> Commands
        GameAPI --> Bus
        Socket --> Commands
        Socket --> Restore
        Commands --> Domain
        Restore --> Domain
        Restore --> Contracts
        GameAPI --> Contracts
        Socket --> Contracts
        Effects --> Contracts
        Feed --> Views
        Feed --> Bus
        Feed --> Effects
        Effects --> Commands
        Effects --> Bus
        Views --> GameAPI
        Views --> Socket
        Bus --> Socket
    end

    Client <-->|"Commands and views"| GameAPI
    Debug <-->|"Control and subscriptions"| Socket
    Commands -->|"Atomic append"| Store[("Branch store")]
    Restore <-->|"Read history and create branches"| Store
    Store -->|"Resume from committed cursor"| Feed
    Store -->|"Read pending work"| Effects
    Effects <-->|"Context and proposal"| LLM["Model provider"]
    Bus --> JSONL["Asynchronous JSONL writer"]
    JSONL --> Files[("Rotated JSONL files")]
    Files --> DuckDB["DuckDB"]
```

The application owns the ports. The game runtime is plain TypeScript and has
its own composition root. It runs headlessly under Bun or in a test harness.
The website talks to it through the game client adapter. During development
both can run locally, and deployment can place them behind the same origin.

The diagram shows data flow. Static dependencies point inward from adapters
toward the application and domain. The runtime owns the event bus, state,
turn progression, projections, and effects. The website owns routing,
layout, and controls. The renderer owns drawing from the scene projection.
The core can start, replay, hydrate, and step a branch without a browser.

| System | Owns |
| --- | --- |
| Scene and interaction | Website controls, pending or rejected command feedback, and a 2D renderer that draws scene data |
| Branch application | Serializing commands per branch, recording outcomes, turn control, and append against an expected head |
| Simulation | Character components, goals, action legality, declarative rules, and deterministic effects on world state |
| Model work | Preparing context, issuing requests, decoding proposals, and matching replies to pending work |
| History and restore | Loading, replaying, checkpointing, forking, validating imports, and tracking branch cursors |
| Projections | Building player views and debugger views from committed state |
| Observability | Streaming typed envelopes and writing JSONL for inspection and queries |

See the [agent harness and shared controller](agent-harness.md) for observations, hex-grid movement, and macros.

See the [runtime walkthrough](runtime-diagrams.md) for the shared controller, text input, routing, and restore diagrams.

See [presentation and loading](presentation.md) for scene frames, transitions, and asset ownership.

## Follow one turn

```mermaid
sequenceDiagram
    actor Player
    participant App as Branch application
    participant Store as Branch store
    participant Work as Pending-work runner
    participant Model
    participant Views as Views and debugger

    Player->>App: Advance turn
    App->>Store: Commit pending character decision
    Store-->>Views: Publish committed turn status
    Store-->>Work: Observe pending decision
    Work->>Model: Request character proposal
    Model-->>Work: Goal and action proposal
    Work->>App: Submit proposal with work ID and generation
    App->>App: Check current branch and interpret rules
    alt Action needs world detail
        App->>Store: Commit pending world proposal
        Store-->>Work: Observe pending world work
        Work->>Model: Request missing world detail
        Model-->>Work: World proposal
        Work->>App: Submit proposal with work ID and generation
        App->>App: Validate world addition and resolve action
    end
    App->>Store: Commit accepted facts or rejection outcome
    Store-->>Views: Publish new state and correlated events
    Views-->>Player: Show consequence in the scene
```

A logical turn may span multiple commits. A debugger step grants one commit
batch while paused. Work already in flight can finish, with its response
queued until another step or resume. Pause and resume are control commands,
so they remain available while progression is paused. Forking or hydrating
starts a fresh runtime generation. Replaying committed events reconstructs a
branch without issuing requests. A standalone checkpoint retains pending work
so the live runner can pick it up after hydration.

## Build from the outside in

| Slice | What we can verify from the outside | Systems needed |
| --- | --- | --- |
| Open the void | The scene opens empty and the debugger sees its initial state | SvelteKit shell, browser renderer, branch creation, reducer, in-memory store, projections |
| Introduce a character | The scene changes and a saved branch restores the same character | Command handling, character table, CUE save decoding, history replay |
| Branch and inspect | Fork before introduction, hydrate a hand-authored checkpoint, and step through the resulting branch | Checkpoint contract, branch control, WebSocket protocol, bus, JSONL sink |
| Advance a turn with a scripted model | A character seeks shelter and a valid world proposal changes the scene | Goal and location components, pending work, proposal contracts, action rules |
| Switch to a live model | The same turn path works with a provider response, and replay reproduces the recorded outcome | Provider adapter, request lifecycle, proposal rejection, correlated telemetry |

Start with an in-process runtime, in-memory branch store, and a scripted
model adapter. Use the existing JSON fixtures as the first save inputs.
Choose durable storage before relying on live branch persistence across a
server restart. The store port must support atomic append against an expected
head and enumeration from a committed cursor. Choose how to host the
WebSocket when wiring the development server and deployment target.

The first world rules can be ordinary pure functions. Add a versioned rule
interpreter when the model needs to propose new rules, with the interpreter
defining the allowed operations and the model supplying rule data.
