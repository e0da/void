module subscription {
  type Projection = { cursor: int, value: int }
  type State = {
    log: List[int],
    view: Projection,
    staged: Projection,
    online: bool,
  }

  var state: State

  pure val empty: Projection = { cursor: 0, value: 0 }
  pure val initial: State = { log: [], view: empty, staged: empty, online: true }

  pure def project(log: List[int], cursor: int): Projection = {
    cursor: cursor,
    value: log.slice(0, cursor).foldl(0, (sum, delta) => sum + delta),
  }

  action init = state' = initial

  action commit(delta: int): bool = all {
    state.log.length() < 3,
    state' = { ...state, log: state.log.append(delta) },
  }

  action capture = state' = { ...state, staged: project(state.log, state.log.length()) }

  action install = all {
    state.online,
    state.staged.cursor >= state.view.cursor,
    state' = { ...state, view: state.staged },
  }

  action disconnect = state' = { ...state, online: false }
  action reconnect = state' = { ...state, online: true }

  action catchUp = all {
    state.online,
    state.view.cursor < state.log.length(),
    state' = { ...state, view: {
      cursor: state.view.cursor + 1,
      value: state.view.value + state.log[state.view.cursor],
    } },
  }

  // The notice can be old, early, repeated, or missing. Durable reads decide
  // which event applies. Periodic catch-up does not need a notice at all.
  action notify(position: int): bool =
    if (state.online and position > state.view.cursor and state.view.cursor < state.log.length())
      catchUp else state' = state

  action step = any {
    commit(-1), commit(1), capture, install, disconnect, reconnect, catchUp,
    all {
      nondet position = Set(1, 2, 3).oneOf()
      notify(position)
    },
  }

  val projectionConsistent = and {
    state.view.cursor <= state.log.length(),
    state.staged.cursor <= state.log.length(),
    state.view == project(state.log, state.view.cursor),
    state.staged == project(state.log, state.staged.cursor),
  }

  run reconnectTest = init
    .then(commit(1))
    .then(capture)
    .then(disconnect)
    .then(commit(-1))
    .then(commit(-1))
    .then(notify(3))
    .then(reconnect)
    .then(install)
    .then(notify(3))
    .expect(state.view == { cursor: 2, value: 0 })
    .then(notify(1))
    .expect(state.view == { cursor: 2, value: 0 })
    .then(catchUp)
    .expect(state.view == { cursor: 3, value: -1 })
}
