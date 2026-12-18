module run_control {
  type Mode = Running | Paused | Stepping
  type Owner = Human | Macro
  type Work = Idle | Waiting(int) | Ready(int)
  type State = {
    generation: int,
    mode: Mode,
    owner: Owner,
    held: bool,
    work: Work,
    ticks: int,
    applied: int,
  }

  var state: State

  pure val initial: State = {
    generation: 0, mode: Running, owner: Human,
    held: false, work: Waiting(0), ticks: 0, applied: 0,
  }

  action init = state' = initial

  action pause = all {
    state.mode == Running,
    state' = { ...state, mode: Paused },
  }

  action grantStep = all {
    state.mode == Paused,
    state' = { ...state, mode: Stepping },
  }

  action resume = all {
    state.mode == Paused,
    state' = { ...state, mode: Running },
  }

  action handoff = state' = {
    ...state, owner: if (state.owner == Human) Macro else Human, held: false,
  }

  action input(owner: Owner, isHeld: bool): bool =
    state' = if (owner == state.owner) { ...state, held: isHeld } else state

  action receive(generation: int): bool =
    state' = if (state.work == Waiting(generation) and generation == state.generation)
      { ...state, work: Ready(generation) } else state

  pure def advance(state: State): State = {
    val progressed = match state.work {
      | Ready(_) => { ...state, work: Idle, applied: state.applied + 1 }
      | _ => { ...state, ticks: state.ticks + 1 }
    }
    { ...progressed, mode: if (state.mode == Stepping) Paused else Running }
  }

  action progress = all {
    state.mode != Paused, state.ticks < 2,
    state' = advance(state),
  }

  action hydrate = all {
    state.generation == 0,
    state' = { ...state,
      generation: 1, mode: Paused,
      held: state.owner == Macro and state.held,
      work: match state.work {
        | Waiting(_) => Waiting(1)
        | Ready(_) => Ready(1)
        | Idle => Idle
      },
    },
  }

  action step = any {
    pause, grantStep, resume, handoff, progress, hydrate,
    all {
      nondet owner = Set(Human, Macro).oneOf()
      nondet isHeld = Bool.oneOf()
      input(owner, isHeld)
    },
    all {
      nondet generation = Set(0, 1).oneOf()
      receive(generation)
    },
  }

  val workConsistent = match state.work {
    | Idle => state.applied == 1
    | Waiting(g) => state.applied == 0 and g == state.generation
    | Ready(g) => state.applied == 0 and g == state.generation
  }

  run pausedReplyTest = init
    .then(pause)
    .then(receive(0))
    .expect(state.mode == Paused and state.work == Ready(0) and state.applied == 0)
    .then(grantStep)
    .then(progress)
    .expect(state.mode == Paused and state.applied == 1 and state.ticks == 0)
    .then(grantStep)
    .then(progress)
    .expect(state.mode == Paused and state.applied == 1 and state.ticks == 1)

  run restoredWorkTest = init
    .then(input(Human, true))
    .then(hydrate)
    .then(receive(0))
    .expect(not(state.held) and state.work == Waiting(1))
    .then(handoff)
    .then(input(Human, true))
    .expect(not(state.held))
    .then(receive(1))
    .then(receive(1))
    .expect(state.work == Ready(1))
}
