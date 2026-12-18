module movement {
  // Four cells of an axial hex grid, with two equally short routes to goal.
  type Hex = (int, int)
  type State = { at: Hex, blocked: Set[Hex], goal: Hex }

  pure val origin: Hex = (0, 0)
  pure val east: Hex = (1, 0)
  pure val southeast: Hex = (0, 1)
  pure val goal: Hex = (1, 1)
  pure val cells = Set(origin, east, southeast, goal)
  pure val directions: List[Hex] = [(1, 0), (0, 1), (-1, 1), (-1, 0), (0, -1), (1, -1)]
  pure val neutral: Hex = (0, 0)

  var state: State

  pure def add(at: Hex, direction: Hex): Hex = (at._1 + direction._1, at._2 + direction._2)
  pure def passable(state: State, at: Hex): bool =
    cells.contains(at) and not(state.blocked.contains(at))

  pure def destination(state: State, direction: Hex): Hex = {
    val at = add(state.at, direction)
    if (directions.indices().exists(i => directions[i] == direction) and passable(state, at))
      at else state.at
  }

  pure def distance(a: Hex, b: Hex): int = {
    val q = a._1 - b._1
    val r = a._2 - b._2
    pure def abs(n: int): int = if (n < 0) -n else n
    (abs(q) + abs(r) + abs(q + r)) / 2
  }

  // A shortest route in this tiny map can always decrease hex distance.
  // A general map will use a pathfinder behind the same input boundary.
  pure def nextInput(state: State): Hex =
    directions.foldl(neutral, (chosen, direction) => {
      val at = destination(state, direction)
      if (chosen == neutral and distance(at, state.goal) < distance(state.at, state.goal))
        direction else chosen
    })

  action init = state' = { at: origin, blocked: Set(), goal: goal }
  action drive(direction: Hex): bool = state' = { ...state, at: destination(state, direction) }
  action macro = drive(nextInput(state))
  action toggle(cell: Hex): bool = all {
    cell != state.at,
    state' = { ...state, blocked: if (state.blocked.contains(cell))
      state.blocked.exclude(Set(cell)) else state.blocked.union(Set(cell)) },
  }

  action step = any {
    macro,
    all {
      nondet i = directions.indices().oneOf()
      drive(directions[i])
    },
    all {
      nondet cell = cells.oneOf()
      toggle(cell)
    },
  }

  val movementLegal = passable(state, state.at)
    and (nextInput(state) == neutral or
      distance(destination(state, nextInput(state)), state.goal) < distance(state.at, state.goal))

  run tieAndReplanTest = init
    .then(macro)
    .expect(state.at == east)
    .then(init)
    .then(toggle(east))
    .then(macro)
    .expect(state.at == southeast)
    .then(macro)
    .expect(state.at == goal and nextInput(state) == neutral)

  run sharedInputTest = init
    .then(drive((1, 0)))
    .expect(state.at == east)
}
