module composition {
  // A movement system and a world-building system compete for one cell.
  type World = { atDoor: bool, wall: bool, spoken: bool }
  type Event = Moved | Built | Spoke
  type System = Movement | Building | Speech
  type View = { canSpeak: bool, doorBlocked: bool }

  var history: List[Event]
  var live: World

  pure val origin: World = { atDoor: false, wall: false, spoken: false }

  pure def evolve(world: World, event: Event): World = match event {
    | Moved => { ...world, atDoor: true }
    | Built => { ...world, wall: true }
    | Spoke => { ...world, spoken: true }
  }

  pure def view(world: World): View = {
    canSpeak: world.atDoor and not(world.spoken), doorBlocked: world.wall,
  }

  pure def replay(events: List[Event]): World = events.foldl(origin, (world, event) => evolve(world, event))

  pure def canApply(world: World, system: System): bool = match system {
    | Movement => not(world.atDoor) and not(world.wall)
    | Building => not(world.atDoor) and not(world.wall)
    | Speech => world.atDoor and not(world.spoken)
  }

  pure def eventFor(system: System): Event = match system {
    | Movement => Moved
    | Building => Built
    | Speech => Spoke
  }

  pure def resolve(world: World, proposals: Set[System]): List[Event] = {
    // Stable ordering for conflicts, followed by rechecking against tentative state.
    val ordered = [Movement, Building, Speech]
    val batch = ordered.foldl({ world: world, events: [] }, (batch, system) =>
      if (proposals.contains(system) and canApply(batch.world, system)) {
        val event = eventFor(system)
        { world: evolve(batch.world, event), events: batch.events.append(event) }
      } else batch)
    batch.events
  }

  action init = all { history' = [], live' = origin }

  pure def propose(world: World, selected: Set[System]): Set[System] =
    selected.filter(system => canApply(world, system))

  action tick(selected: Set[System]): bool = {
    val events = resolve(live, propose(live, selected))
    all {
      history' = history.concat(events),
      live' = events.foldl(live, (world, event) => evolve(world, event)),
    }
  }

  action step = {
    nondet selected = Set(Movement, Building, Speech).powerset().oneOf()
    tick(selected)
  }

  val consistent = live == replay(history)
    and view(live) == view(replay(history))
    and not(live.atDoor and live.wall)
    and (not(live.spoken) or live.atDoor)

  run conflictTest = init
    .then(tick(Set(Movement, Building, Speech)))
    .expect(history == [Moved] and view(live).canSpeak)
    .then(tick(Set(Speech)))
    .expect(history == [Moved, Spoke] and not(view(live).canSpeak))
}
