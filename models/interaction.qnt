module interaction {
  type Token = { generation: int, id: int }
  type Opportunity = Closed | Open(Token)
  type State = {
    generation: int,
    nextId: int,
    near: bool,
    opportunity: Opportunity,
    submitted: Set[Token],
  }

  var state: State

  pure def initial: State = {
    generation: 0, nextId: 0, near: false,
    opportunity: Closed, submitted: Set(),
  }

  action init = state' = initial

  action move(near: bool): bool = all {
    state.near != near,
    state' = { ...state, near: near,
      opportunity: if (near) state.opportunity else Closed },
  }

  action activate = all {
    state.near,
    state.opportunity == Closed,
    state.nextId < 2,
    state' = { ...state,
      nextId: state.nextId + 1,
      opportunity: Open({ generation: state.generation, id: state.nextId }),
    },
  }

  action cancel = all {
    state.opportunity != Closed,
    state' = { ...state, opportunity: Closed },
  }

  action submit(token: Token, valid: bool): bool =
    // An invalid draft or a stale request leaves the simulation unchanged.
    if (valid and state.opportunity == Open(token)) all {
      state' = { ...state, opportunity: Closed,
        submitted: state.submitted.union(Set(token)) },
    } else state' = state

  action hydrate = all {
    state.generation < 1,
    // Preserve the in-world interaction while issuing a fresh transport token.
    state' = { ...state, generation: state.generation + 1,
      opportunity: match state.opportunity {
        | Closed => Closed
        | Open(token) => Open({ ...token, generation: state.generation + 1 })
      },
    },
  }

  action step = any {
    move(true), move(false), activate, cancel, hydrate,
    all {
      nondet generation = Set(0, 1).oneOf()
      nondet id = Set(0, 1).oneOf()
      nondet valid = Bool.oneOf()
      submit({ generation: generation, id: id }, valid)
    },
  }

  val currentOpportunity = match state.opportunity {
    | Closed => true
    | Open(token) => state.near and token.generation == state.generation
      and token.id < state.nextId and not(state.submitted.contains(token))
  }

  run retryAndRestoreTest = init
    .then(move(true))
    .then(activate)
    .then(submit({ generation: 0, id: 0 }, false))
    .expect(state.opportunity == Open({ generation: 0, id: 0 }))
    .then(hydrate)
    .then(submit({ generation: 0, id: 0 }, true))
    .expect(state.submitted == Set())
    .then(submit({ generation: 1, id: 0 }, true))
    .then(submit({ generation: 1, id: 0 }, true))
    .expect(state.opportunity == Closed
      and state.submitted == Set({ generation: 1, id: 0 }))
}
