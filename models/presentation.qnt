module presentation {
  type Scene = Void | Interior
  type Request = { scene: Scene, generation: int }
  type State = {
    desired: Request,
    visible: Scene,
    pending: bool,
    cached: Set[Scene],
  }

  var state: State

  pure val initial: State = {
    desired: { scene: Void, generation: 0 },
    visible: Void, pending: false, cached: Set(Void),
  }

  action init = state' = initial

  action selectScene(scene: Scene): bool = all {
    state.desired.generation < 2,
    val cached = state.cached.contains(scene)
    state' = { ...state,
      desired: { scene: scene, generation: state.desired.generation + 1 },
      pending: not(cached),
      visible: if (cached) scene else state.visible,
    },
  }

  action loaded(request: Request): bool = {
    val activate = state.pending and request == state.desired
    state' = { ...state, cached: state.cached.union(Set(request.scene)),
      visible: if (activate) request.scene else state.visible,
      pending: state.pending and not(activate),
    }
  }

  action step = any {
    selectScene(Void), selectScene(Interior),
    all {
      nondet scene = Set(Void, Interior).oneOf()
      nondet generation = Set(1, 2).oneOf()
      loaded({ scene: scene, generation: generation })
    },
  }

  val sceneConsistent = state.cached.contains(state.visible)
    and (state.pending or state.visible == state.desired.scene)

  run supersededLoadTest = init
    .then(selectScene(Interior))
    .expect(state.pending and state.visible == Void)
    .then(selectScene(Void))
    .then(loaded({ scene: Interior, generation: 1 }))
    .expect(state.visible == Void and not(state.pending)
      and state.cached.contains(Interior))
}
