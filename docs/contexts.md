# Contexts and nested worlds

Pass context as a value at the application boundary. Use composition to
create a child context with inherited defaults and explicit overrides. A
Svelte provider can distribute a view or client to website controls. It
does not supply context to the headless runtime.

```mermaid
flowchart TD
    Parent["Outer context: world A, branch main"] --> Defaults["Inheritable settings: rules, visibility, bindings"]
    Defaults --> Child["Child context: world B, branch main"]
    Defaults --> Sibling["Sibling context: world C, branch main"]
    Override["Local rule override"] --> Child
    Child --> Command["Command bound to world B and its branch"]
    Child --> Work["Pending work captures effective inputs"]
    Work --> Reply["Reply checked against target, generation, and work ID"]
```

Distinguish three parts of a context:

| Part | Examples | How it changes |
| --- | --- | --- |
| Address | World ID, branch ID, optional actor ID | Set explicitly when entering a world, switching branch, or selecting an actor |
| Inheritable defaults | Rule set, bindings, observation policy | Resolve an allowlisted override from child to parent |
| Capabilities | Which operations this caller may perform | Grant at the application boundary and narrow when delegating to children |

Context overrides do not grant capabilities. Use the effective context at
scheduling time to construct pending work. Persist the effective inputs and
their versions when they affect simulation decisions. A late reply still
passes the current command handler's legality checks and must target the
same world, branch, runtime generation, and work ID. Pure reducers receive
committed facts and do not resolve context from a process-global variable.

A nested world is an explicit relationship between stable world IDs.
For example, a parent may contain a portal to the child. The relationship
can carry local defaults, while a change to where the child is shown does
not change its identity or move its history. Bind runtime addresses to IDs
rather than a mutable UI path. An initial design with one parent per nested
world and an acyclic hierarchy gives inherited defaults an unambiguous
source. Ordinary portal links can have their own rules.

Start with independent branches and one writer per branch. If two spaces
need to participate in the same atomic transition, keep them under one
branch writer and move the entity in one event batch. Introduce an explicit
transfer coordinator only if separate writers become necessary. The
[transfer model](../models/transfer.qnt) sketches the extra behavior a
coordinator needs for cancellation, retry, and delayed arrival. It assumes
authoritative coordinator state and does not verify distributed recovery.

The [context model](../models/context.qnt) exercises overriding rule
defaults, parent isolation, and dispatch with a captured context after the
default changes. It has two worlds and one setting. It does not establish
properties for arbitrary depth, permission policy, or migrations.
