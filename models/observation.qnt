module observation {
  type World = { visibleDoor: bool, hiddenCount: int, cursor: int, actorRevision: int }
  type View = { visibleDoor: bool, revision: int, canActivate: bool }
  type Pair = { left: World, right: World }

  var worlds: Pair

  pure val origin: World = { visibleDoor: false, hiddenCount: 0, cursor: 0, actorRevision: 0 }
  action init = worlds' = { left: origin, right: origin }

  pure def project(world: World): View = {
    visibleDoor: world.visibleDoor,
    revision: world.actorRevision,
    canActivate: world.visibleDoor,
  }

  pure def reveal(world: World): World = {
    ...world, visibleDoor: true, cursor: world.cursor + 1,
    actorRevision: world.actorRevision + 1,
  }

  pure def hiddenEvent(world: World): World = {
    ...world, hiddenCount: world.hiddenCount + 1, cursor: world.cursor + 1,
  }

  action hiddenLeft = all {
    worlds.left.hiddenCount < 2,
    worlds' = { ...worlds, left: hiddenEvent(worlds.left) },
  }

  action hiddenRight = all {
    worlds.right.hiddenCount < 2,
    worlds' = { ...worlds, right: hiddenEvent(worlds.right) },
  }

  action revealBoth = all {
    not(worlds.left.visibleDoor),
    worlds' = { left: reveal(worlds.left), right: reveal(worlds.right) },
  }

  action step = any { hiddenLeft, hiddenRight, revealBoth, worlds' = worlds }

  val observationsEqual = project(worlds.left) == project(worlds.right)

  // A negative control: exposing the global cursor distinguishes these worlds.
  val globalCursorEqual = worlds.left.cursor == worlds.right.cursor

  run hiddenActivityTest = init
    .then(hiddenLeft)
    .expect(observationsEqual and not(globalCursorEqual))
    .then(revealBoth)
    .expect(observationsEqual and project(worlds.left).canActivate)
    .then(hiddenRight)
    .expect(observationsEqual)
}
