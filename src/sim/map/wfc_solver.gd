# src/sim/map/wfc_solver.gd
# Estágio 2: WFC de sockets por quadra. Colapsa a célula de menor entropia
# (menos opções), com desempate e sorteio ponderado por RNG semeado,
# propaga por fila e faz backtracking. O orçamento conta decisões
# desfeitas (max_backtracks): um teto de colapsos totais faria toda quadra
# 24x24 falhar. Estourou: a quadra é refeita com seed+1, até max_attempts;
# depois, erro explícito.
# Não escreve no esqueleto: devolve a variante de cada célula livre.
class_name WfcSolver
extends RefCounted

const Adjacency := preload("res://src/sim/map/adjacency.gd")
const WfcDomain := preload("res://src/sim/map/wfc_domain.gd")
const SkeletonGrid := preload("res://src/sim/map/skeleton_grid.gd")
const SeededRNG := preload("res://src/sim/seeded_rng.gd")

const FIXED := -1


class Result:
	var ok := false
	var region: Rect2i
	# Variante por célula da região, linha a linha; FIXED nas células do esqueleto.
	var variants := PackedInt32Array()
	var attempts := 0
	var decisions := 0
	var backtracks := 0
	var first_cell := -1


var max_backtracks := 200
var max_attempts := 8

var _adj: Adjacency
var _domain: WfcDomain
var _rng: SeededRNG
var _decisions := 0
var _backtracks := 0
var _first_cell := -1


func _init(adjacency: Adjacency) -> void:
	_adj = adjacency
	_domain = WfcDomain.new(adjacency)


# allowed: máscaras por célula da grade (LotMasks); vazio = sem restrição.
func solve_block(grid: SkeletonGrid, block: Rect2i, seed_value: int,
		allowed := PackedInt64Array()) -> Result:
	var result := Result.new()
	result.region = block
	if not _domain.usable:
		push_error("WfcSolver: tabela de adjacência inutilizável, quadra %s recusada" % str(block))
		return result
	if not allowed.is_empty() and allowed.size() != grid.width * grid.height:
		push_error("WfcSolver: %d máscaras para grade %dx%d" % [allowed.size(), grid.width, grid.height])
		return result
	for attempt in max_attempts:
		result.attempts = attempt + 1
		if _try(grid, block, seed_value + attempt, allowed):
			result.ok = true
			result.decisions = _decisions
			result.backtracks = _backtracks
			result.first_cell = _first_cell
			result.variants = _collapsed_variants()
			return result
	push_error("WfcSolver: quadra %s sem solução em %d tentativas" % [str(block), max_attempts])
	return result


func _try(grid: SkeletonGrid, block: Rect2i, seed_value: int, allowed: PackedInt64Array) -> bool:
	_rng = SeededRNG.new(seed_value)
	_decisions = 0
	_backtracks = 0
	_first_cell = -1
	if not _domain.reset(grid, block, allowed):
		return false
	var all_free: Array[int] = []
	for i in _domain.masks.size():
		if _domain.is_free(i):
			all_free.append(i)
	if not _domain.propagate(all_free):
		return false
	return _search()


# Backtracking iterativo: cada decisão guarda o snapshot dos domínios. Em
# contradição, volta à última decisão e proíbe a variante escolhida.
func _search() -> bool:
	var stack: Array[Dictionary] = []
	while true:
		var cell := _lowest_entropy_cell()
		if cell == -1:
			return true
		_decisions += 1
		if _first_cell == -1:
			_first_cell = cell
		var variant := _weighted_pick(_domain.masks[cell])
		stack.append({
			"masks": _domain.masks.duplicate(), "counts": _domain.counts.duplicate(),
			"cell": cell, "variant": variant,
		})
		_domain.set_mask(cell, 1 << variant)
		var queue: Array[int] = [cell]
		while not _domain.propagate(queue):
			var retry := _undo(stack)
			if retry == -1:
				return false
			queue = [retry]
	return false


# Restaura a última decisão sem a variante escolhida; se ela esvaziar,
# sobe mais um nível. Devolve a célula a repropagar, ou -1 quando acabou a
# pilha ou o orçamento de backtracking.
func _undo(stack: Array[Dictionary]) -> int:
	while not stack.is_empty():
		_backtracks += 1
		if _backtracks > max_backtracks:
			return -1
		var frame: Dictionary = stack.pop_back()
		_domain.masks = frame["masks"]
		_domain.counts = frame["counts"]
		var cell: int = frame["cell"]
		_domain.set_mask(cell, _domain.masks[cell] & ~(1 << int(frame["variant"])))
		if _domain.masks[cell] != 0:
			return cell
	return -1


# Menor número de opções entre as células ainda não colapsadas. Empates
# sorteados pelo RNG semeado, nunca pelo primeiro índice.
func _lowest_entropy_cell() -> int:
	var best_count := 1 << 30
	var ties: Array[int] = []
	for i in _domain.masks.size():
		if not _domain.is_free(i):
			continue
		var count := _domain.counts[i]
		if count <= 1 or count > best_count:
			continue
		if count < best_count:
			best_count = count
			ties.clear()
		ties.append(i)
	if ties.is_empty():
		return -1
	return ties[_rng.range_int(0, ties.size() - 1)]


func _weighted_pick(mask: int) -> int:
	var total := 0.0
	for v in _adj.variant_count():
		if mask & (1 << v):
			total += _adj.variant_weight[v]
	var roll := _rng.next_float() * total
	var last := -1
	for v in _adj.variant_count():
		if mask & (1 << v):
			last = v
			roll -= _adj.variant_weight[v]
			if roll <= 0.0:
				return v
	return last


func _collapsed_variants() -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(_domain.masks.size())
	for i in out.size():
		out[i] = _bit_index(_domain.masks[i]) if _domain.is_free(i) else FIXED
	return out


static func _bit_index(mask: int) -> int:
	var v := 0
	while mask > 1:
		mask >>= 1
		v += 1
	return v
