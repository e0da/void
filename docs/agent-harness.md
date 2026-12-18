# Agent harness and shared controller

A character sees a local observation and a menu of actions. A player, a macro
driver, or a scripted behavior can control an entity through the same virtual
controller. The simulation consumes input at logical ticks and validates
every resulting action.

```mermaid
flowchart LR
    World["Committed world state"] --> Observe["Character observation and affordances"]
    Observe --> YAML["YAML view"]
    YAML --> Harness["Shared agent harness"]
    Harness --> Request["Typed request"]
    Request --> Macro["Macro driver and pathfinder"]
    Player["Keyboard, mouse, gamepad"] --> Input["Browser input adapter"]
    Macro --> Controller["Virtual controller"]
    Input --> Controller
    Controller --> Tick["Simulation tick"]
    Tick --> World
    Request --> Social["Intent and text submission commands"]
    Social --> World
```

## Observation and actions

Project the actor's position, visible terrain and entities, relevant speech,
available actions, and the outcome of the previous request. Use stable IDs
and an actor-local observation revision. Keep the committed branch cursor
on the server and debugger side. YAML is the readable view of the
observation. Derive it from typed data. Use CUE-backed schemas for actions
and validate their arguments and current availability at execution. A
structured tool call is one way to send the typed request.
[Structured Outputs](https://developers.openai.com/api/docs/guides/structured-outputs)

```yaml
actor: ada
at: { q: 0, r: 0 }
visible:
  - { id: shelter, kind: doorway, at: { q: 2, r: -1 } }
actions:
  - { name: walk-to, arguments: [destination] }
  - { name: approach-and-activate, arguments: [targetId] }
  - { name: think, arguments: [summary] }
  - { name: talk, arguments: [text] }
```

These are proposed menu labels. Reconcile them with the vocabulary when
defining the contracts. `think` records a short in-character statement of
intent for the debugger. `talk` uses an open text opportunity. The resulting utterance has an in-world
audience determined by the simulation. See the [runtime walkthrough](runtime-diagrams.md) for the open and submit flow. Characters can express a desire for
an affordance that is missing. The game master can propose a world addition
for the application to validate.

## Controller and ticks

Use Xbox-style controls with left and right sticks, analog triggers, bumpers,
north/south/east/west face buttons, D-pad, start/menu and select/view, and
left and right stick clicks. Normalize keyboard and pointer bindings in the
browser adapter. The browser Gamepad API exposes standard-mapped axes and
buttons as snapshots. Poll those in the browser and publish changes to the
same input model that receives keyboard and pointer events.
[W3C Gamepad specification](https://www.w3.org/TR/2024/WD-gamepad-20240401/)

Track held state and latch press/release edges until the next logical tick
consumes them. This preserves taps shorter than a tick. Clear held state
on disconnect, loss of control, or macro cancellation. Begin with one
controller owner per entity and explicit handoff. Record the accepted input
at tick boundaries with the committed simulation outcomes for debugging.
Replay applies the committed facts. A checkpoint retains logical time,
controller state and latched edges, and any active macro progress needed
to resume a run.
[Unity Input System timing](https://docs.unity.cn/Packages/com.unity.inputsystem%401.13/manual/timing-optimize-dynamic-update.html)

## Hex movement and macros

Use axial coordinates `{ q, r }` and six neighbors in the simulation.
The canvas maps those coordinates to pixels independently. Quantize a
movement stick vector into six directions in the control mapping.
With equal-cost movement, start with breadth-first search. Add A* with
hex distance if search size warrants it. Use deterministic neighbor order
to make equally short routes reproducible.
[Red Blob Games hex grids](https://www.redblobgames.com/grids/hexagons/)

A walk macro finds a route and emits the controller intent for the next
step. A composite macro can approach a reachable adjacent cell, orient,
and tap Activate. The simulation still resolves collisions, interaction
range, and target validity. Give macros explicit outcomes such as arrived,
blocked, target missing, and cancelled. Replan when the route becomes
invalid. Keep script steps as typed data and use logical ticks for timing.
Voyager demonstrates reusable executable skills with feedback in an
embodied environment. Void can start with authored, versioned macros.
[Voyager paper](https://arxiv.org/abs/2305.16291)

## Shared harness and game master

Start with one scheduler, one model adapter, and separate actor contexts.
Wake a model at decision points such as a completed macro or incoming
speech. Let the same harness run a game-master role when a world proposal
is needed. Store character knowledge and pending decisions in game state,
with actor-scoped observations for roleplay. Transport and model credentials
stay in adapters.

Use deterministic rules for exact legality, schedules, and scripted
responses. Use a classifier when a fuzzy input such as dialogue needs a
label for routing. Use generation when a character needs novel dialogue
or a game master needs to propose something new. Classifiers can be cheaper
when the label set is stable and the model is small. Measure accuracy,
abstention, latency, and avoided generation calls with recorded examples.
Persist any nondeterministic result that affects the world.
[Anthropic workflow routing](https://www.anthropic.com/engineering/building-effective-agents)

### OneJev as a decision adapter

OneJev returns probabilities for typed questions about text and visual
inputs in one forward pass. Put it behind a decision port and start with a
text-only evaluation on actual game observations. For instance, classify
an utterance as a request for help, an offer, or other. A rule can map a
high-confidence answer to a scripted response. An uncertain or unsupported
case can go to the game master. Rules still determine whether the resulting
action is legal. [OneJev project](https://github.com/OmniJev/OneJev)

Evaluate held-out examples for accuracy, calibration, abstention, and
end-to-end latency against a rules baseline and the generative model.
Record the model and question versions, option scores, and routing outcome
under the turn's correlation ID. Persist any classification outcome that
affects the simulation so replay can use that result.

## First experiment

Place an actor and an activatable object on a small hex map. Let the player
walk to it and activate it with mapped controls. Reset, then submit a scripted
agent request to approach and activate the same object. Compare committed
outcomes and inspect the input trace. Save a checkpoint mid-macro, hydrate
it, and verify that it resumes on the same logical step. Connect a live
model after that loop works.
