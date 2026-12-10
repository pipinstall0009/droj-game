class_name PlayerStateMachine
extends RefCounted
## Конечный автомат состояний игрока.

enum State {
	IDLE,
	MOVE,
	ATTACK,
	DASH,
	STUN,
	DEAD,
}

signal state_changed(prev_state: State, next_state: State)

const TRANSITIONS: Dictionary[int, Array] = {
	State.IDLE: [State.MOVE, State.ATTACK, State.DASH, State.STUN, State.DEAD],
	State.MOVE: [State.IDLE, State.ATTACK, State.DASH, State.STUN, State.DEAD],
	State.ATTACK: [State.IDLE, State.MOVE, State.DASH, State.STUN, State.DEAD],
	State.DASH: [State.IDLE, State.MOVE, State.STUN, State.DEAD],
	State.STUN: [State.IDLE, State.MOVE, State.DEAD],
	State.DEAD: [],
}

var current: State = State.IDLE


func transition_to(next_state: State) -> bool:
	if next_state == current:
		return false
	var allowed: Array = TRANSITIONS.get(current, [])
	if not allowed.has(next_state):
		return false
	var prev: State = current
	current = next_state
	state_changed.emit(prev, current)
	return true
