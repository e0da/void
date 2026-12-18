# Runtime walkthrough

## System connections

```mermaid
flowchart LR
    Human["Player"] --> Site["SvelteKit website"]
    Site --> Canvas["Canvas and input adapter"]
    Site --> Text["Text form"]
    Canvas --> Client["Browser client"]
    Text --> Client

    subgraph Runtime["Headless Bun runtime"]
        Commands["Branch command handler"]
        Controller["Virtual controller"]
        Tick["Logical tick"]
        Rules["Simulation rules"]
        Store[("Branch history")]
        Views["Scene, agent, and debugger projections"]
        Harness["Shared agent harness"]
        Macro["Macro driver"]
        Bus["Typed event bus"]
        Restore["Replay and hydrate"]

        Commands --> Controller
        Controller --> Tick
        Tick --> Rules
        Commands --> Rules
        Rules --> Store
        Store --> Views
        Store --> Bus
        Views --> Harness
        Harness --> Macro
        Macro --> Commands
        Harness --> Commands
        Store --> Restore
        Restore --> Commands
    end

    Client -->|"Commands"| Commands
    Views --> Client
    Harness <-->|"Typed decision requests"| Models["Scripted model, OneJev, or generative model"]
    Views --> Debug["Debugger WebSocket"]
    Bus --> Debug
    Debug --> Commands
    Bus --> JSONL["JSONL writer"]
    JSONL --> DuckDB["DuckDB"]
```

The controller carries button, stick, and trigger state. Text and macro
requests travel through the application command port. The macro drives the
controller for physical actions. The simulation owns the conditions under
which those inputs can open an interaction.

## Open, fill, submit

```mermaid
sequenceDiagram
    actor Driver as Player or agent driver
    participant Control as Virtual controller
    participant Game as Simulation
    participant Port as Website form or agent harness

    Driver->>Control: Tap Activate near a valid target
    Control->>Game: Sample press on logical tick
    Game->>Game: Check target and interaction rules
    Game-->>Port: Project open text opportunity with ID and constraints
    Port->>Port: Collect text locally
    Port->>Game: Submit text with opportunity ID
    Game->>Game: Check actor, opportunity, and text
    alt Accepted
        Game-->>Port: Commit utterance or other text outcome and close
    else Invalid text
        Game-->>Port: Return validation feedback and keep opportunity open
    else Invalidated opportunity
        Game-->>Port: Return closed status
    end
```

A text opportunity identifies its actor, purpose, target if applicable, and
constraints. One active opportunity per actor is enough for the first slice.
The browser form owns its editable draft. The harness can produce and submit
the whole value in one call. The authoritative boundary is submission.
Dialogue is the first purpose. Further purposes can reuse the contract if
gameplay needs them. An in-character intent summary for the debugger is a
separate action with its own visibility.

```mermaid
stateDiagram-v2
    [*] --> Closed
    Closed --> Open: Valid interaction opens opportunity
    Open --> Open: Draft changes locally or validation fails
    Open --> Closed: Valid submission commits outcome
    Open --> Closed: Cancel or interaction becomes invalid
```

## Plan and drive

```mermaid
flowchart TD
    Observe["Actor-scoped YAML observation"] --> Menu["Choose from available actions"]
    Menu --> Route{"Decision needed"}
    Route -->|"Known behavior"| Rule["Scripted rule"]
    Route -->|"Bounded interpretation"| Classify["Optional OneJev classification"]
    Route -->|"New dialogue or world proposal"| Generate["Generative role"]
    Classify -->|"Confident label"| Rule
    Classify -->|"Uncertain"| Generate
    Rule --> Validate["Validate typed request"]
    Generate --> Validate
    Validate --> Kind{"Request kind"}
    Kind -->|"Walk or approach and activate"| Macro["Path to target and drive controller at ticks"]
    Kind -->|"Submit text"| Submit["Submit through the open opportunity"]
    Kind -->|"Record intent"| Think["Record in-character intent summary"]
    Kind -->|"World proposal"| Apply["Validate and apply world rules"]
    Macro --> Result["Outcome enters next observation"]
    Submit --> Result
    Think --> Result
    Apply --> Result
```

## Save, inspect, and resume

```mermaid
flowchart LR
    Accepted["Accepted input and simulation outcomes"] --> Commit["Commit at branch boundary"]
    Commit --> History[("Branch history")]
    History --> Replay["Replay into state"]
    History --> Fork["Fork at cursor"]
    Commit --> Checkpoint["Standalone checkpoint"]
    Checkpoint --> Hydrate["Hydrate into fresh runtime generation"]
    Hydrate --> Work["Resume active macro and pending work"]
    Commit --> Bus["Shared event bus"]
    Bus --> Live["Live debugger"]
    Bus --> Trace["JSONL trace"]
```

The checkpoint carries any open text opportunity, controller state needed to
continue, and the current macro step. A UI draft is local and can be
collected again after restore. Scope submissions to the current branch and
runtime generation so a stale browser or agent request cannot submit to a
restored interaction. A human control session reconnects with neutral
physical input, while a persisted macro can restore its scripted input at
the next tick.

## Simplifications for the first slice

| Area | Start with | Add when needed |
| --- | --- | --- |
| Text | One interaction opens one text opportunity. Submit or cancel through the command port. | Multiple simultaneous prompts or draft persistence |
| Motion | One hex per eligible tick. Equal-cost paths and deterministic neighbor order. | Weighted terrain or continuous movement |
| Macros | Two authored macros for walk and approach-and-activate, using ordinary controller state | A declarative scripting language |
| Drivers | One owner per entity. One scripted harness and the human input adapter. | Driver arbitration or simultaneous control |
| Inference | Use recorded examples to compare rules and OneJev. Keep the scripted harness for the first playable slice. | Live classification and generation once their decision points are exercised |
| Telemetry | Emit controller changes and accepted tick inputs. Correlate with macro and interaction outcomes. | Higher-rate raw input traces if needed for diagnosis |

The first integration scenario can exercise the full loop with a single
character and a target that accepts text. Walk over, press Activate, enter
text, submit, and observe the committed outcome. Repeat with the scripted
harness. Checkpoint once mid-walk and once with the opportunity open.
