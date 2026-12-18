package void

import "void.local/architecture"

#GameEventName: or([for name, _ in architecture.names.gameEvents {name}])

#ID:       string & =~"^[a-zA-Z0-9][a-zA-Z0-9_-]{0,127}$"
#Position: int & >=1 & <=9007199254740991

#Cursor: {
	position!: #Position
	eventId!:  #ID
}

#ForkPoint: {
	branchId!: #ID
	at!:       #Cursor
}

#Character: {
	name!: string & !=""
}

#StateV1: {
	characters!: [#ID]: #Character
}

#SnapshotV1: {
	stateVersion!: 1
	at!:           #Cursor
	state!:        #StateV1
}

#EventV1: {
	eventVersion!: 1
	id!:           #ID
	position!:     #Position
	body!:         #WorldStarted | #CharacterIntroduced
}

#WorldStarted: {
	type!: #GameEventName & "world.started"
}

#CharacterIntroduced: {
	type!:        #GameEventName & "character.introduced"
	characterId!: #ID
	character!:   #Character
}

#SaveV1: {
	formatVersion!: 1
	worldId!:       #ID
	branch!: {
		id!:         #ID
		forkedFrom?: #ForkPoint
	}
	events!:   [#EventV1 & {position: 1, body: #WorldStarted}, ...(#EventV1 & {body: #CharacterIntroduced})]
	snapshot?: #SnapshotV1
}
