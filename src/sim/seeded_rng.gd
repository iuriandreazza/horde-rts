# src/sim/seeded_rng.gd
# RNG determinístico (xorshift32) para a simulação. Toda aleatoriedade em
# src/sim/ passa por aqui; randi()/randf() globais são proibidos (AGENTS.md 3).
class_name SeededRNG
extends RefCounted

const _MASK := 0xFFFFFFFF
const _GOLDEN := 0x9E3779B9

var _state: int


func _init(seed_value: int) -> void:
	_state = seed_value & _MASK
	if _state == 0:
		_state = _GOLDEN


func next_int() -> int:
	var x := _state
	x ^= (x << 13) & _MASK
	x ^= x >> 17
	x ^= (x << 5) & _MASK
	_state = x
	return x


func next_float() -> float:
	return next_int() / 4294967296.0


func range_int(min_value: int, max_value: int) -> int:
	if max_value < min_value:
		push_error("SeededRNG.range_int: max %d < min %d" % [max_value, min_value])
		return min_value
	if max_value == min_value:
		return min_value
	return min_value + next_int() % (max_value - min_value + 1)


func chance(probability: float) -> bool:
	return next_float() < probability
