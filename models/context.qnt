module context {
  type World = Outer | Inner
  type Rules = Default | Quiet
  type Override = Inherit | Replace(Rules)
  type Context = { world: World, rules: Rules }
  type State = { localRules: Override, outerWrites: int, innerWrites: int }

  var state: State

  pure val outer: Context = { world: Outer, rules: Default }

  pure def enter(parent: Context, child: World, change: Override): Context = {
    world: child,
    rules: match change {
      | Inherit => parent.rules
      | Replace(rules) => rules
    },
  }

  pure def write(state: State, context: Context): State =
    if (context.world == Outer) { ...state, outerWrites: state.outerWrites + 1 }
    else { ...state, innerWrites: state.innerWrites + 1 }

  action init = state' = { localRules: Inherit, outerWrites: 0, innerWrites: 0 }
  action overrideRules(change: Override): bool = state' = { ...state, localRules: change }

  action dispatch(context: Context): bool = all {
    state.outerWrites + state.innerWrites < 2,
    state' = write(state, context),
  }

  action step = any {
    overrideRules(Inherit),
    overrideRules(Replace(Quiet)),
    dispatch(outer),
    dispatch(enter(outer, Inner, state.localRules)),
  }

  val scopeIsolated = {
    val inner = enter(outer, Inner, state.localRules)
    val sibling = enter(outer, Inner, Inherit)
    and {
      inner.world == Inner,
      outer.rules == Default,
      sibling.rules == Default,
      write(state, inner).outerWrites == state.outerWrites,
      write(state, outer).innerWrites == state.innerWrites,
    }
  }

  run capturedContextTest = init
    .then(overrideRules(Replace(Quiet)))
    .then(all {
      val captured = enter(outer, Inner, state.localRules)
      all {
        captured.rules == Quiet,
        overrideRules(Inherit).then(dispatch(captured)),
      },
    })
    .expect(state.outerWrites == 0 and state.innerWrites == 1
      and enter(outer, Inner, state.localRules).rules == Default)
}
