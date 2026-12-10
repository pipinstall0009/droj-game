class_name EnemyStateMachine
extends RefCounted
## Конечный автомат врага с таблицей переходов.

enum State {
	PATROL,
	CHASE,
	ATTACK,
	STAGGER,
	DEAD,
}

const TRANSITIONS: Dictionary[int, Array] = {
	State.PATROL: [State.CHASE, State.STAGGER, State.DEAD],
	State.CHASE: [State.PATROL, State.ATTACK, State.STAGGER, State.DEAD],
	State.ATTACK: [State.CHASE, State.STAGGER, State.DEAD],
	State.STAGGER: [State.PATROL, State.CHASE, State.DEAD],
	State.DEAD: [],
}

var current: State = State.PATROL


func transition_to(next_state: State) -> bool:
	if next_state == current:
		return false
	var allowed: Array = TRANSITIONS.get(current, [])
	if not allowed.has(next_state):
		return false
	current = next_state
	return true
