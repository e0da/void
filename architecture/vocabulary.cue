package architecture

// Keys are the canonical spellings used in paths and wire names.
#Word: string & =~"^[a-z]+(-[a-z]+)*$"

#Entry: {
	meaning: string & !=""
}

#Resource: {
	meaning:   string & !=""
	namespace: or([for name, _ in namespaces {name}])
	plural:    #Word
	commands: [#Word]: #Entry
	events: [#Word]:   #Entry
}

namespaces: [#Word]: #Entry
namespaces: {
	game: meaning:      "World state and the actions that advance it."
	debugger: meaning:  "Inspection and control of a running game."
	telemetry: meaning: "Observations used to trace and analyze execution."
}

resources: [#Word]: #Resource
resources: {
	world: {
		namespace: "game"
		meaning:   "The simulated setting shared by a lineage of branches."
		plural:    "worlds"
		commands: start: meaning: "Create the initial void."
		events: started: meaning: "The initial void was created."
	}
	character: {
		namespace: "game"
		meaning:   "An entity capable of forming goals and attempting actions."
		plural:    "characters"
		commands: introduce: meaning: "Add a character to the world."
		events: introduced: meaning:  "A character became part of the world."
	}
	branch: {
		namespace: "game"
		meaning:   "An independently advancing history within a world."
		plural:    "branches"
		commands: {
			fork: meaning:    "Start a branch from a selected point in existing history."
			hydrate: meaning: "Start a runnable branch from a standalone checkpoint."
		}
		events: {}
	}
	turn: {
		namespace: "game"
		meaning:   "One logical opportunity for a character to decide and act."
		plural:    "turns"
		commands: advance: meaning: "Begin the next logical opportunity to act."
		events: {}
	}
}

terms: [#Word]: #Entry
terms: {
	entity: meaning:         "A stable identifier to which world components can be attached."
	component: meaning:      "A typed piece of world state keyed by entity ID."
	system: meaning:         "Game logic that operates on entities through their components."
	command: meaning:        "A request for the application to perform an operation."
	event: meaning:          "A fact committed to branch history."
	cursor: meaning:         "A branch position paired with the event ID at that position."
	projection: meaning:     "A view derived from committed state or history."
	save: meaning:           "A portable artifact containing a branch's full event history."
	snapshot: meaning:       "A cached state at a cursor within a save."
	checkpoint: meaning:     "Standalone state sufficient to resume play from that point."
	"pending-work": meaning: "Durable work awaiting a result from an effect."
	"scene-frame": meaning:  "Plain data describing what the canvas should draw."
}

// Names are derived from the glossary keys for every consumer.
names: {
	commands: {
		for resource, definition in resources {
			for verb, _ in definition.commands {
				"\(definition.namespace).\(resource).\(verb)": true
			}
		}
	}
	gameEvents: {
		for resource, definition in resources if definition.namespace == "game" {
			for verb, _ in definition.events {
				"\(resource).\(verb)": true
			}
		}
	}
}
