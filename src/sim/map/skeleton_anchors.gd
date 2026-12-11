# src/sim/map/skeleton_anchors.gd
# Estágio 1, parte B: âncoras de gameplay (base, marcos, extração, sucata)
# e pinos com vizinhança proibida explícita. Cada âncora ocupa uma quadra
# exclusiva.
class_name SkeletonAnchors
extends RefCounted

const SkeletonCell := preload("res://src/sim/map/skeleton_cell.gd")
const SkeletonGrid := preload("res://src/sim/map/skeleton_grid.gd")
const SeededRNG := preload("res://src/sim/seeded_rng.gd")
const BlockProfile := preload("res://src/data/map/block_profile.gd")

var _grid: SkeletonGrid
var _profile: BlockProfile
var _rng: SeededRNG
var _free: Array[Rect2i] = []
var _anchors: Array[Dictionary] = []
var _base_cell := Vector2i.ZERO


func _init(grid: SkeletonGrid, profile: BlockProfile, rng: SeededRNG) -> void:
	_grid = grid
	_profile = profile
	_rng = rng


func place(regions: Array[Rect2i]) -> Array[Dictionary]:
	_free = regions.duplicate()
	var needed := 2 + _profile.landmark_max + _profile.scrap_zone_count
	if _free.size() < needed:
		push_error("SkeletonAnchors: %d quadras para %d ancoras" % [_free.size(), needed])
		return _anchors
	var center := Vector2i(_grid.width / 2, _grid.height / 2)
	_base_cell = _put(&"base", &"base", _closest_to(center))
	_place_landmarks()
	_put(&"extraction", &"extraction", _farthest_from_base())
	_place_scrap_zones()
	_mark_pins()
	return _anchors


# Marcos espalhados: do mais distante da base para o mais próximo,
# evitando quadras vizinhas de outro marco quando possível.
func _place_landmarks() -> void:
	var max_count := mini(_profile.landmark_max, _profile.landmark_names.size())
	var count := _rng.range_int(_profile.landmark_min, max_count)
	var by_distance := _free.duplicate()
	by_distance.sort_custom(func(a: Rect2i, b: Rect2i) -> bool:
		return _dist(a) > _dist(b))
	var picked: Array[Rect2i] = []
	for r: Rect2i in by_distance:
		if picked.size() < count and not _adjacent_to_any(r, picked):
			picked.append(r)
	for r: Rect2i in by_distance:
		if picked.size() < count and not picked.has(r):
			picked.append(r)
	for i in picked.size():
		_put(_profile.landmark_names[i], &"landmark", picked[i])


# Peso cresce com o quadrado da distância da base: sucata fica mais
# abundante longe do refúgio (gradiente de recurso do GDD).
func _place_scrap_zones() -> void:
	var max_d := 1.0
	for r in _free:
		max_d = maxf(max_d, _dist(r))
	for i in _profile.scrap_zone_count:
		var total := 0.0
		for r in _free:
			total += pow(_dist(r) / max_d, 2.0)
		var roll := _rng.next_float() * total
		var chosen := _free[_free.size() - 1]
		for r in _free:
			roll -= pow(_dist(r) / max_d, 2.0)
			if roll <= 0.0:
				chosen = r
				break
		_put(StringName("scrap_%d" % (i + 1)), &"scrap", chosen)


func _put(anchor_name: StringName, kind: StringName, region: Rect2i) -> Vector2i:
	_free.erase(region)
	var size := _profile.anchor_size
	var origin := region.position + (region.size - Vector2i(size, size)) / 2
	for dx in size:
		for dy in size:
			var c := _grid.cell(origin.x + dx, origin.y + dy)
			c.type = SkeletonCell.Type.ANCHOR
			c.anchor_name = anchor_name
	var center := origin + Vector2i(size / 2, size / 2)
	_anchors.append({"name": anchor_name, "kind": kind, "cell": center})
	return center


# Anel de 1 célula ao redor de cada âncora vira PIN: colapsado, com os
# vizinhos intocáveis (âncora, fora do mapa) declarados na máscara.
func _mark_pins() -> void:
	for y in _grid.height:
		for x in _grid.width:
			if _grid.cell(x, y).type != SkeletonCell.Type.ANCHOR:
				continue
			for d in SkeletonCell.DIRS:
				var n := Vector2i(x, y) + d
				if _grid.in_bounds(n.x, n.y) and _grid.cell(n.x, n.y).type == SkeletonCell.Type.BLOCK:
					_grid.cell(n.x, n.y).type = SkeletonCell.Type.PIN
	for y in _grid.height:
		for x in _grid.width:
			if _grid.cell(x, y).type == SkeletonCell.Type.PIN:
				_grid.cell(x, y).forbidden = _forbidden_mask(x, y)


func _forbidden_mask(x: int, y: int) -> int:
	var mask := 0
	for d in SkeletonCell.DIRS:
		var n := Vector2i(x, y) + d
		if not _grid.in_bounds(n.x, n.y) or _grid.cell(n.x, n.y).type == SkeletonCell.Type.ANCHOR:
			mask |= SkeletonCell.bit_for(d)
	return mask


func _closest_to(point: Vector2i) -> Rect2i:
	var best := _free[0]
	for r in _free:
		if _center(r).distance_to(point) < _center(best).distance_to(point):
			best = r
	return best


func _farthest_from_base() -> Rect2i:
	var best := _free[0]
	for r in _free:
		if _dist(r) > _dist(best):
			best = r
	return best


func _adjacent_to_any(r: Rect2i, others: Array[Rect2i]) -> bool:
	var grown := r.grow(_profile.corridor_width() + 1)
	for o in others:
		if grown.intersects(o):
			return true
	return false


func _dist(r: Rect2i) -> float:
	return Vector2(_center(r)).distance_to(Vector2(_base_cell))


func _center(r: Rect2i) -> Vector2i:
	return r.position + r.size / 2
