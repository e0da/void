# Code layout and import boundaries

Start in one repository with one Bun lockfile. Give the website and game
runtime separate entry points and TypeScript configurations. Add directories
as their first files arrive.

```text
src/
  routes/                    # SvelteKit pages, forms, upload actions
  lib/
    ui/                      # Svelte controls, GameCanvas, debugger panel
    server/                  # Website-side secrets and server actions
  app.html

game/
  domain/                    # State, component tables, rules, events, reducer
  application/
    ports/                   # Commands and query interfaces, storage and effect interfaces
    branch/                  # Branch commands such as fork and hydrate
    character/               # Character commands such as introduce
    turn/                    # Turn commands such as advance
    projections/             # Scene and debugger views

  protocol/                  # CUE-derived wire types and codecs
  browser/
    client/                  # Game and debugger transport clients
    canvas/                  # Drawing, hit testing, and canvas lifecycle
  runtime/
    main.ts                  # Bun entry point and composition root
    adapters/
      transport/             # Game endpoint and debugger WebSocket
      storage/               # Branch store and checkpoint persistence
      models/                # Scripted model and live provider
      telemetry/             # Event bus implementation and JSONL sink

schema/                      # Authoritative CUE contracts
fixtures/                    # Portable saves and checkpoints
docs/
mise.toml
```

`GameCanvas.svelte` mounts the renderer with a canvas element, subscribes
to scene frames, and disposes both on unmount. The canvas adapter draws frames
and reports input intents to the browser client. The browser client submits
commands. The runtime still works with a null renderer or from a CLI.
Checkpoint upload uses an ordinary website control and sends the bytes to
the runtime for decoding and validation.

See the [naming and vocabulary rules](naming.md) for organization within each layer.

## Allowed imports

| From | May import |
| --- | --- |
| Domain | Other domain modules |
| Application | Application modules and domain |
| Protocol | Protocol modules and generated codec dependencies |
| Browser client and canvas | Browser modules and protocol, plus browser APIs |
| Runtime adapters | Application ports, domain values as needed, protocol, and platform or provider libraries |
| Bun composition root | Runtime adapters, application, and protocol |
| SvelteKit website | Website modules, browser modules, and protocol |

The website's server actions can call the runtime over its transport using
the wire contract. Each runtime adapter implements a port and receives peer
capabilities through composition. Keep rule evaluation, replay, and decisions
inward from those ports. Map between domain values and the wire format at the
transport or persistence boundary.

## Enforce it in mise

- Type-check domain and application with an ECMAScript-only library set and
  no ambient Bun, Node, or DOM types. Give the browser and Bun entry points
  separate TypeScript configurations with their respective platform types.
- Use dependency-cruiser to enforce the resolved import graph. Include
  type-only imports, resolve aliases, reject cycles and unresolved imports,
  and make out-of-layer imports errors. Only the website may import Svelte,
  SvelteKit, `$app/*`, or `.svelte` modules.
- Use SvelteKit's server-only boundary for website secrets. Keep
  `svelte-check` focused on the website and run the independent game
  type checks alongside it.
- Wire all checks into `mise run check`. When adding the import rules, verify
  that a domain import of `svelte` and a browser import of the branch store
  each fail through the normal check entry point.

Dependency rules and TypeScript configs are part of the first scaffold.
The current repo contains the CUE contracts and design docs.
