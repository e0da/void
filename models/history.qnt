module history {
  type ExpectedHead = { isFork: bool, eventId: int }
  type Event = { id: int, delta: int }
  type Checkpoint = { at: int, value: int }
  type Branch = { events: List[Event], head: int, value: int, checkpoint: Checkpoint }

  var main: Branch
  var fork: Branch
  var forked: bool
  var nextId: int

  pure val empty: Branch = {
    events: [], head: 0, value: 0, checkpoint: { at: 0, value: 0 },
  }

  pure def replay(events: List[Event], seed: int): int =
    events.foldl(seed, (value, event) => value + event.delta)

  action init = all {
    main' = empty, fork' = empty, forked' = false, nextId' = 1,
  }

  pure def appendEvent(branch: Branch, event: Event): Branch = {
    ...branch, events: branch.events.append(event), head: event.id,
    value: branch.value + event.delta,
  }

  action commit(isFork: bool, expected: ExpectedHead, delta: int): bool = {
    val branch = if (isFork) fork else main
    val accepted = expected.isFork == isFork and expected.eventId == branch.head and nextId <= 3 and (not(isFork) or forked)
    val updated = if (accepted) appendEvent(branch, { id: nextId, delta: delta }) else branch
    all {
      main' = if (isFork) main else updated,
      fork' = if (isFork) updated else fork,
      forked' = forked,
      nextId' = if (accepted) nextId + 1 else nextId,
    }
  }

  action forkAt(at: int): bool = all {
    not(forked), at >= 0, at <= main.events.length(),
    val prefix = main.events.slice(0, at)
    all {
      main' = main,
      fork' = { ...empty, events: prefix, value: replay(prefix, 0),
        head: if (at == 0) 0 else prefix[at - 1].id },
      forked' = true, nextId' = nextId,
    },
  }

  pure def checkpoint(branch: Branch): Branch = {
    ...branch, checkpoint: { at: branch.events.length(), value: branch.value },
  }

  action save(isFork: bool): bool = all {
    not(isFork) or forked,
    main' = if (isFork) main else checkpoint(main),
    fork' = if (isFork) checkpoint(fork) else fork,
    forked' = forked, nextId' = nextId,
  }

  action step = any {
    all {
      nondet isFork = Bool.oneOf()
      nondet expectedBranch = Bool.oneOf()
      nondet eventId = Set(0, 1, 2, 3).oneOf()
      nondet delta = Set(-1, 1).oneOf()
      commit(isFork, { isFork: expectedBranch, eventId: eventId }, delta)
    },
    all {
      nondet at = Set(0, 1, 2, 3).oneOf()
      forkAt(at)
    },
    all {
      nondet isFork = Bool.oneOf()
      save(isFork)
    },
  }

  pure def consistent(branch: Branch): bool = {
    val at = branch.checkpoint.at
    val events = branch.events
    and {
      branch.value == replay(events, 0),
      branch.head == (if (events.length() == 0) 0 else events[events.length() - 1].id),
      at <= events.length(),
      branch.checkpoint.value == replay(events.slice(0, at), 0),
      branch.value == replay(events.slice(at, events.length()), branch.checkpoint.value),
    }
  }

  val historyConsistent = consistent(main) and consistent(fork)

  run forkAndReplayTest = init
    .then(commit(false, { isFork: false, eventId: 0 }, 1))
    .then(save(false))
    .then(forkAt(1))
    .then(commit(true, { isFork: false, eventId: 1 }, 1))
    .expect(fork.head == 1 and nextId == 2)
    .then(commit(false, { isFork: false, eventId: 1 }, 1))
    .then(commit(false, { isFork: false, eventId: 1 }, -1))
    .then(commit(true, { isFork: true, eventId: 1 }, -1))
    .expect(historyConsistent and main.value == 2 and fork.value == 0
      and main.head == 2 and fork.head == 3)
}
