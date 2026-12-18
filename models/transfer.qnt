module transfer {
  // A coordinator owns authority. Local copies are projections of that authority.
  type Location = Source | InTransit(int) | Destination
  type State = {
    location: Location,
    nextToken: int,
    cancelled: Set[int],
    arrivals: Set[int],
  }

  var state: State

  pure val initial: State = {
    location: Source, nextToken: 0, cancelled: Set(), arrivals: Set(),
  }

  action init = state' = initial

  action depart = all {
    state.location == Source,
    state.nextToken < 2,
    state' = { ...state, location: InTransit(state.nextToken), nextToken: state.nextToken + 1 },
  }

  action arrive(token: int): bool =
    state' = if (state.location == InTransit(token)) {
      ...state, location: Destination, arrivals: state.arrivals.union(Set(token)),
    } else state

  action cancel(token: int): bool =
    state' = if (state.location == InTransit(token)) {
      ...state, location: Source, cancelled: state.cancelled.union(Set(token)),
    } else state

  action step = any {
    depart,
    all {
      nondet token = Set(0, 1).oneOf()
      arrive(token)
    },
    all {
      nondet token = Set(0, 1).oneOf()
      cancel(token)
    },
  }

  val transferSafe = and {
    state.cancelled.intersect(state.arrivals) == Set(),
    state.arrivals.size() <= 1,
    (state.location == Destination) == (state.arrivals.size() == 1),
    match state.location {
      | Source => true
      | Destination => true
      | InTransit(token) => token < state.nextToken
        and not(state.cancelled.contains(token))
        and not(state.arrivals.contains(token))
    },
  }

  run delayedArrivalTest = init
    .then(depart)
    .then(cancel(0))
    .then(depart)
    .then(arrive(0))
    .expect(state.location == InTransit(1))
    .then(arrive(1))
    .then(arrive(1))
    .then(cancel(1))
    .expect(state.location == Destination
      and state.arrivals == Set(1) and state.cancelled == Set(0))
}
