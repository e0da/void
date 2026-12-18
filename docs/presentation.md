# Worlds, scenes, transitions, and assets

A world owns simulation state and history. A scene is a view of a world from
a camera, with the render data needed to draw it. A transition can change
the simulation location, the presented scene, or both. Resource lifetime
belongs to the component that owns the resource.

| Concept | Owner | First representation |
| --- | --- | --- |
| World and location | Simulation | Stable IDs, hex positions, portal relations |
| Scene | Projection and browser client | World and branch address, camera, visible draw items |
| Scene graph | Renderer, when needed | Derived parent-child transforms for visual attachments |
| Asset manifest | Build and presentation adapters | Asset ID, version, kind, and bundle membership |
| Asset cache | Browser renderer | Loaded and decoded handles keyed by asset ID and version |
| Gameplay content | Simulation and storage | Validated, versioned terrain, rules, and entity definitions |

Start with a flat scene frame grouped by draw order, such as terrain,
entities, effects, and overlays. Canvas converts axial coordinates to
pixels and handles picking. Add a scene graph when attached visuals need
hierarchical transforms or groups need local visibility. For example, a
held object can inherit its actor's visual transform. A nested world is a
simulation relationship. A portal showing its child world would render a
separate scene frame for that world, potentially into a clipped region.

See [timing and physics](timing-and-physics.md) for the simulation, canvas, and audio clocks.

## Transition and loading

```mermaid
sequenceDiagram
    actor Player
    participant Game as Simulation
    participant View as Scene projection
    participant Client as Browser scene session
    participant Assets as Asset loader

    Player->>Game: Activate portal
    Game->>Game: Validate destination and commit location change
    Game-->>View: Project committed destination
    View-->>Client: Destination frame and asset IDs
    Client->>Assets: Load missing assets for current scene generation
    Assets-->>Client: Ready or failed
    Client->>Client: Check generation before adopting loaded scene
    Client-->>Player: Draw scene or fallback
```

If the destination's terrain or rule data is needed to determine whether
the move is legal, load and validate it before committing the transition.
Model that wait as pending domain work when it must survive a checkpoint.
If the runtime already knows the destination, commit immediately. Keep
simulation time independent of browser downloads.

A camera pan or fade is presentation state. A browser may draw placeholders
until assets are ready. If it keeps an old frame during a transition, gate
world input or resolve it against the new committed scene explicitly.
Never hit-test a frozen old view and send the result as an action in the
new world. A newer scene request supersedes the older request. A late asset
completion can warm the cache if its asset version still matches, and only
the current request can activate a scene.

## Resource ownership

- The SvelteKit page mounts and unmounts the canvas session and its UI
  listeners. The session owns animation, scene subscriptions, and asset
  leases. The headless runtime owns game sessions, branch writers, and
  pending gameplay work.
- Give visual assets stable IDs and immutable versions. Define the manifest
  in CUE when introducing the first asset bundle. A scene frame references
  IDs. A browser adapter resolves URLs and owns decoded handles. Keep
  handles, URLs that are only delivery details, and load progress out of
  game saves.
- Acquire assets for the active and incoming scenes. Share in-flight loads
  and cached handles for the same asset version. Release after a scene stops
  using them. Introduce an eviction policy once assets compete for memory.
- Start the void with canvas primitives. Add one small bundle for the first
  interior and placeholders for missing visual assets. Assets that carry
  gameplay data follow the simulation content loading path.

The [presentation model](../models/presentation.qnt) checks a narrow race:
a newer scene is selected while an earlier load is outstanding. It models
two scenes, successful completions, and bounded generation numbers. It
does not check streaming, asset budget, loading failure, or camera blends.
