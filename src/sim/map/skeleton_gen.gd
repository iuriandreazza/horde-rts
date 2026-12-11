# src/sim/map/skeleton_gen.gd
# Estágio 1 da geração procedural: planta do quarteirão antes do WFC.
# Ruas em eixos irregulares, quadras 8x8..24x24, becos de 1..2 células,
# âncoras de gameplay posicionadas e alcançáveis, pinos com vizinhança
# proibida explícita. Determinístico por seed (M2-01a).
class_name SkeletonGen
extends RefCounted

# Dependências por caminho: o runner de testes roda em checkout limpo,
# sem o cache de classes globais do editor (CI headless).
const SkeletonCell := preload("res://src/sim/map/skeleton_cell.gd")
const SeededRNG := preload("res://src/sim/seeded_rng.gd")
const BlockProfile := preload("res://src/data/map/block_profile.gd")

const LANDMARK_NAMES: Array[StringName] = [
	&"mercado", &"escola", &"igreja", &"posto", &"farmacia",
]
const DIRS: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0),
]

var profile: BlockProfile
var anchors: Array[Dictionary] = []

var _rng: SeededRNG
var _grid: Array[SkeletonCell] = []
var _regions: Array[Rect2i] = []
var _w := 0
var _h := 0


func generate(seed_value: int) -> void:
	_rng = SeededRNG.new(seed_value)
	_w = profile.map_width
	_h = profile.map_height
	_grid.resize(_w * _h)
	for i in _grid.size():
		_grid[i] = SkeletonCell.new()
	anchors.clear()
	_place_streets()
	_regions = _block_regions()
	_carve_alleys()
	_place_anchors()
	_mark_pins()


func cell(x: int, y: int) -> SkeletonCell:
	return _grid[y * _w + x]


func grid_size() -> Vector2i:
	return Vector2i(_w, _h)


func block_regions() -> Array[Rect2i]:
	return _regions


func _place_streets() -> void:
	var street_half := (profile.street_width - 1) / 2
	var corridor_half := street_half + profile.sidewalk_width
	for c in _axis_positions(_w, corridor_half):
		for y in _h:
			for dx in range(-corridor_half, corridor_half + 1):
				var x := c + dx
				if not _in_bounds(x, y):
					continue
				cell(x, y).type = _corridor_type(dx, street_half)
	for c in _axis_positions(_h, corridor_half):
		for x in _w:
			for dy in range(-corridor_half, corridor_half + 1):
				var y := c + dy
				if not _in_bounds(x, y) or cell(x, y).type == SkeletonCell.Type.STREET:
					continue
				cell(x, y).type = _corridor_type(dy, street_half)


func _corridor_type(offset: int, street_half: int) -> SkeletonCell.Type:
	if absi(offset) <= street_half:
		return SkeletonCell.Type.STREET
	return SkeletonCell.Type.SIDEWALK


func _axis_positions(length: int, corridor_half: int) -> Array[int]:
	# Eixos irregulares: passo entre ruas = corredor + bloco em
	# [block_min, block_max]. O bloco final é fechado para também caber no
	# intervalo, garantindo quadras 8x8..24x24 até a borda do mapa.
	var positions: Array[int] = []
	var corridor := corridor_half * 2 + 1
	var min_final := corridor + profile.block_min + profile.block_min
	var x := _rng.range_int(10, 18)
	while length - x - corridor_half >= min_final:
		positions.append(x)
		x += corridor + _rng.range_int(profile.block_min, profile.block_max)
	if length - x - corridor_half >= profile.block_min:
		positions.append(x)
	_close_last_block(positions, length, corridor_half)
	return positions


func _close_last_block(positions: Array[int], length: int, corridor_half: int) -> void:
	# Se o bloco final estourou block_max (a última rua foi a última que
	# coube no loop), reposiciona-a para o bloco final e o anterior caírem
	# em [block_min, block_max].
	if positions.size() < 2:
		return
	var corridor := corridor_half * 2 + 1
	var last_block := length - positions[positions.size() - 1] - corridor_half
	if last_block <= profile.block_max:
		return
	var prev := positions[positions.size() - 2]
	var lo := maxi(profile.block_min, length - corridor_half - prev - corridor - profile.block_max)
	var hi := mini(profile.block_max, length - corridor_half - prev - corridor - profile.block_min)
	if lo > hi:
		return
	positions[positions.size() - 1] = length - corridor_half - _rng.range_int(lo, hi)


func _block_regions() -> Array[Rect2i]:
	var visited := PackedByteArray()
	visited.resize(_w * _h)
	var regions: Array[Rect2i] = []
	for i in _w * _h:
		if visited[i] or not _is_block_area(_grid[i]):
			continue
		var origin := Vector2i(i % _w, i / _w)
		var rect := Rect2i(origin, Vector2i(1, 1))
		var stack: Array[int] = [i]
		visited[i] = 1
		while not stack.is_empty():
			var idx: int = stack.pop_back()
			var c := Vector2i(idx % _w, idx / _w)
			# Rect2i é value type: atualiza inline, função não veria a mutação
			rect.position = Vector2i(mini(rect.position.x, c.x), mini(rect.position.y, c.y))
			rect.end = Vector2i(maxi(rect.end.x, c.x + 1), maxi(rect.end.y, c.y + 1))
			for d in DIRS:
				var n := c + d
				if not _in_bounds(n.x, n.y):
					continue
				var nidx := n.y * _w + n.x
				if visited[nidx] or not _is_block_area(_grid[nidx]):
					continue
				visited[nidx] = 1
				stack.append(nidx)
		regions.append(rect)
	return regions


func _is_block_area(c: SkeletonCell) -> bool:
	match c.type:
		SkeletonCell.Type.STREET, SkeletonCell.Type.SIDEWALK:
			return false
		_:
			return true


func _carve_alleys() -> void:
	for region: Rect2i in _regions:
		if not _rng.chance(profile.alley_chance):
			continue
		_carve_alley(region)


func _carve_alley(region: Rect2i) -> void:
	var width := _rng.range_int(profile.alley_min_width, profile.alley_max_width)
	var through := _rng.chance(0.5)
	if _rng.chance(0.5):
		var y := _rng.range_int(region.position.y, region.end.y - width)
		var length := region.size.x if through else mini(_rng.range_int(4, profile.alley_max_dead_end), region.size.x)
		for dx in length:
			for k in width:
				var c := cell(region.position.x + dx, y + k)
				if c.type == SkeletonCell.Type.BLOCK:
					c.type = SkeletonCell.Type.ALLEY
	else:
		var x := _rng.range_int(region.position.x, region.end.x - width)
		var length := region.size.y if through else mini(_rng.range_int(4, profile.alley_max_dead_end), region.size.y)
		for dy in length:
			for k in width:
				var c := cell(x + k, region.position.y + dy)
				if c.type == SkeletonCell.Type.BLOCK:
					c.type = SkeletonCell.Type.ALLEY


func _place_anchors() -> void:
	var base_region := _region_closest_to(Vector2i(_w / 2, _h / 2))
	_place_anchor(&"base", &"base", base_region)
	var used: Array[Rect2i] = [base_region]
	_place_landmarks(used)
	var extraction_region := _farthest_region(used)
	used.append(extraction_region)
	_place_anchor(&"extraction", &"extraction", extraction_region)
	_place_scrap_zones(used)


func _place_anchor(name: StringName, kind: StringName, region: Rect2i) -> void:
	var size := profile.anchor_size
	var cx := region.position.x + (region.size.x - size) / 2
	var cy := region.position.y + (region.size.y - size) / 2
	for dx in size:
		for dy in size:
			var c := cell(cx + dx, cy + dy)
			c.type = SkeletonCell.Type.ANCHOR
			c.anchor_name = name
	anchors.append({
		"name": name,
		"kind": kind,
		"cell": Vector2i(cx + size / 2, cy + size / 2),
	})


func _place_landmarks(used: Array[Rect2i]) -> void:
	var count := _rng.range_int(profile.landmark_min, profile.landmark_max)
	var base_cell := _anchor_cell(&"base")
	var candidates: Array[Rect2i] = []
	for r in _regions:
		if not used.has(r):
			candidates.append(r)
	candidates.sort_custom(func(a: Rect2i, b: Rect2i) -> bool:
		return _center(a).distance_to(base_cell) > _center(b).distance_to(base_cell))
	var picked: Array[Rect2i] = []
	for r in candidates:
		if picked.size() >= count:
			break
		if not _adjacent_to_any(r, picked):
			picked.append(r)
	for r in candidates:
		if picked.size() >= count:
			break
		if not picked.has(r):
			picked.append(r)
	for i in picked.size():
		_place_anchor(LANDMARK_NAMES[i], &"landmark", picked[i])
		used.append(picked[i])


func _place_scrap_zones(used: Array[Rect2i]) -> void:
	var base_cell := _anchor_cell(&"base")
	var free: Array[Rect2i] = []
	for r in _regions:
		if not used.has(r):
			free.append(r)
	var max_d := 1.0
	for r in free:
		max_d = maxf(max_d, _center(r).distance_to(base_cell))
	for i in profile.scrap_zone_count:
		if free.is_empty():
			break
		var region := _weighted_pick(free, base_cell, max_d)
		free.erase(region)
		used.append(region)
		_place_anchor(StringName("scrap_%d" % (i + 1)), &"scrap", region)


# Peso cresce com o quadrado da distância da base: sucata fica mais
# abundante longe do refúgio (gradiente de recurso do GDD).
func _weighted_pick(candidates: Array[Rect2i], base_cell: Vector2i, max_d: float) -> Rect2i:
	var weights: Array[float] = []
	var total := 0.0
	for r in candidates:
		var d := _center(r).distance_to(base_cell) / max_d
		weights.append(d * d)
		total += weights[weights.size() - 1]
	var roll := _rng.next_float() * total
	var acc := 0.0
	for i in candidates.size():
		acc += weights[i]
		if roll <= acc:
			return candidates[i]
	return candidates[candidates.size() - 1]


func _mark_pins() -> void:
	# Anel de 1 célula ao redor de cada âncora vira PIN: colapsado, com
	# vizinhança proibida explícita para o WFC.
	for y in _h:
		for x in _w:
			if cell(x, y).type != SkeletonCell.Type.ANCHOR:
				continue
			for d in DIRS:
				var n := Vector2i(x + d.x, y + d.y)
				if not _in_bounds(n.x, n.y):
					continue
				var nc := cell(n.x, n.y)
				if nc.type != SkeletonCell.Type.BLOCK:
					continue
				nc.type = SkeletonCell.Type.PIN
				nc.forbidden = _forbidden_mask(n.x, n.y)


func _forbidden_mask(x: int, y: int) -> int:
	var mask := 0
	for d in DIRS:
		var n := Vector2i(x + d.x, y + d.y)
		if not _in_bounds(n.x, n.y) or not cell(n.x, n.y).is_walkable():
			mask |= _bit_for(d)
	return mask


func _bit_for(d: Vector2i) -> int:
	if d == Vector2i(0, -1):
		return SkeletonCell.N_BIT
	if d == Vector2i(1, 0):
		return SkeletonCell.E_BIT
	if d == Vector2i(0, 1):
		return SkeletonCell.S_BIT
	return SkeletonCell.W_BIT


func _anchor_cell(name: StringName) -> Vector2i:
	for a in anchors:
		if a["name"] == name:
			return a["cell"]
	return Vector2i.ZERO


func _farthest_region(used: Array[Rect2i]) -> Rect2i:
	var base_cell := _anchor_cell(&"base")
	var best := _regions[0]
	var best_d := -1.0
	for r in _regions:
		if used.has(r):
			continue
		var d := _center(r).distance_to(base_cell)
		if d > best_d:
			best_d = d
			best = r
	return best


func _region_closest_to(point: Vector2i) -> Rect2i:
	var best := _regions[0]
	var best_d := INF
	for r in _regions:
		var d := _center(r).distance_to(point)
		if d < best_d:
			best_d = d
			best = r
	return best


func _adjacent_to_any(r: Rect2i, others: Array[Rect2i]) -> bool:
	var grown := r.grow(1)
	for o in others:
		if grown.intersects(o):
			return true
	return false


func _center(r: Rect2i) -> Vector2i:
	return r.position + r.size / 2


func _in_bounds(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < _w and y < _h
