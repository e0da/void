# Simulation, visual, and audio time

Void starts with discrete hex moves. Commands and scheduled actions advance
logical time. A controller macro can request a tick while it is active. An
idle world does not need a continuous physics loop. A fixed-rate driver can
supply ticks when real-time controller play needs them. The driver lives
outside the pure simulation and never changes the size of an individual
simulation step to match a browser frame.

```mermaid
flowchart LR
    Input["Controller state and latched edges"] --> Sim["Authoritative tick or command"]
    Sim --> History["Committed outcomes"]
    History --> Visual["Scene snapshots"]
    History --> Cues["Audio cues"]
    Visual --> Canvas["Canvas at animation-frame cadence"]
    Cues --> Audio["Web Audio scheduler"]
    Canvas <-->|"Shared presentation timeline"| Audio
```

The canvas and Web Audio each consume a projection of the same committed
outcomes. They can share presentation timestamps without using each other's
callback loops. Asset decoding stays asynchronous.

| Work | Timing | Technique |
| --- | --- | --- |
| Hex moves, occupancy, rules | Discrete logical steps | Commit integer cell changes. No integrator. |
| Continuous authoritative physics if introduced | Fixed timestep | Accumulate monotonic elapsed time in the driver, step with a constant delta, and bound catch-up work. Use controlled substeps for solver quality. |
| Camera, fades, sprite interpolation | Variable render cadence | Sample by animation timestamp. Clamp or reset frame deltas after suspension for stateful cosmetics. |
| Sound effects and music | Audio clock | Schedule with Web Audio lookahead. Keep scene or branch generations on queued cues. |

## Interpolation and scheduling

Lerp continuous render values using `a + (b - a) * alpha`, where
`alpha = clamp((renderTime - t0) / (t1 - t0), 0, 1)` for two distinct
snapshot times. Transform authoritative hex positions into canvas positions
before drawing. For the first slice a committed move can supply a from-cell,
to-cell, and presentation duration. Hit testing that determines a game
action resolves against the committed position. Position interpolation is
visual. Occupancy, teleports, scene changes, and hydrations switch or reset
at a boundary. For angles interpolate along the shortest arc.

With a local fixed-step loop, interpolating the previous and current
snapshots using the accumulator remainder introduces roughly one tick of
presentation delay. With remote snapshots, use their timeline and a small
interpolation buffer if delivery jitter calls for it. Hold the last
available state on underrun initially. Limit catch-up steps per wake and
retain outstanding authoritative work or explicitly fall behind wall time.
For variable-rate camera smoothing use a time-based coefficient such as
`1 - exp(-rate * dt)` when exponential smoothing fits the effect.
[Fixed timestep and interpolation](https://new.gafferongames.com/post/fix_your_timestep/)

Map simulation cue times to `AudioContext.currentTime` through a
presentation anchor. Use a shared presentation delay for a sound that must
line up with an interpolated animation, such as a footfall. UI sounds can
play promptly on their own path. Deduplicate one-shot cues by event identity
within the playback generation. On seek, restore, or scene change, stop or
fade invalid scheduled sounds and rebuild ambience from the new view.
Restoring a branch should not play its entire historical event log.
[Web Audio timing](https://www.w3.org/TR/webaudio/) · [Lookahead scheduling](https://web.dev/articles/audio-scheduling)

## Integration choices

- **Grid movement:** transition between legal cells. The canvas can animate
  the move without introducing velocity or acceleration into the simulation.
- **Simple continuous bodies:** start with semi-implicit Euler for simple
  acceleration and velocity at fixed steps if custom dynamics are warranted.
  Use analytic motion where it fits, such as cosmetic ballistic effects
  without collisions.
- **Rope or cloth:** position Verlet is a reasonable choice for particle
  positions with distance constraints. It stores current and previous
  positions. Constraint solving is a separate concern. Placement, resets,
  and any checkpoint of authoritative rope state must preserve the relevant
  history and solver inputs. Cosmetic motion can stay entirely in the renderer.
  [Jakobsen, Advanced Character Physics](https://edelkas.github.io/n/files/bib/jakobsen.pdf)
- **Rigid bodies, joints, friction, and contacts:** use a dedicated solver
  such as Box2D when gameplay calls for those behaviors. Follow its fixed
  timestep and substep guidance. Replay committed outcomes. If resuming
  continuous physics must reproduce subsequent behavior, test the actual
  checkpoint boundary and solver state rather than assuming a fixed delta
  guarantees cross-platform equality.
  [Box2D simulation guide](https://box2d.org/documentation/md_simulation.html)

## Audio composition and spatial mixing

Use one Web Audio context for the browser game session. Compose concurrent
voices with a small routing graph. An audio projection supplies momentary
cues and desired persistent emitters. A cue can specify an asset ID, event
ID, presentation time, mix category, and optional world position or emitter
ID. Persistent emitters use stable IDs so reconciliation updates a loop
instead of starting another copy.

```mermaid
flowchart LR
    World["World cue or emitter"] --> Voice["Voice gain and optional spatialization"]
    Voice --> Effects["Effects gain"]
    Voice --> Dialogue["Dialogue gain"]
    Voice --> Ambience["Ambience gain"]
    Score["Music"] --> Music["Music gain"]
    Controls["UI sounds"] --> UI["UI gain"]
    Effects --> Master["Master gain"]
    Dialogue --> Master
    Ambience --> Master
    Music --> Master
    UI --> Master
    Master --> Output["Web Audio destination"]
```

Each voice routes to one category by default. Add a send only when a
shared effect such as room reverb needs it. Use gain automation for fades
and ducking, with independent category controls. Budget headroom as sounds
sum. Add a voice cap and priority policy if dense scenes need it.

For the first 2D world, listen from the controlled character or an
explicit spectator position. Project emitter offset onto the listener's
right axis for stereo pan and apply a tunable falloff based on world
distance. Camera zoom does not change world distance. Decode shared
buffers asynchronously and schedule independent voices on the audio clock.
Use a full spatial panner if orientation, elevation, or directional
emitters matter. [Web Audio spatialization](https://developer.mozilla.org/en-US/docs/Web/API/Web_Audio_API/Web_audio_spatialization_basics)

Scene transitions reconcile emitter sets and crossfade ambience. Keep
nested-world sound scoped to the listening world by default. Later, a
portal can contribute an explicitly filtered or attenuated send. Rules
about what characters hear stay in the simulation. The listener's device
volume, muting, and mix settings are presentation choices.
