# src/sim/map/skeleton_anchors.gd
# Estágio 1, parte B: âncoras de gameplay (base, extração, marcos, sucata)
# e pinos. Cada âncora ocupa uma quadra exclusiva, cercada por um pátio
# PIN fechado (8-vizinhança) e ligada à calçada por um acesso PIN reto:
# o WFC não pode emparedar uma âncora.
class_name SkeletonAnchors
extends RefCounted

const SkeletonCell := preload("res://src/sim/map/skeleton_cell.gd")
const SkeletonGrid := preload("res://src/sim/map/skeleton_grid.gd")
const SeededRNG := preload("res://src/sim/seeded_rng.gd")
const BlockProfile := preload("res://src/data/map/block_profile.gd")

var anchors: Array[Dictionary] = []
# Quadras sem âncora; únicas onde o estágio de becos pode escavar.
var free_regions: Array[Rect2i] = []

var _grid: SkeletonGrid
var _profile: BlockProfile
var _rng: SeededRNG
var _base_cell := Vector2i.ZERO


func _init(grid: SkeletonGrid, profile: BlockProfile, rng: SeededRNG) -> void:
	_grid = grid
	_profile = profile
	_rng = rng


func place(regions: Array[Rect2i]) -> bool:
	free_regions = regions.duplicate()
	var needed := 2 + _profile.landmark_max + _profile.scrap_zone_count
	if free_regions.size() < needed:
		push_error("SkeletonAnchors: %d quadras para %d ancoras" % [free_regions.size(), needed])
		return false
	var center := Vector2i(_grid.width / 2, _grid.height / 2)
	_base_cell = _put(&"base", &"base", _closest_to(center))
	# Extração antes dos marcos: fica sempre na quadra mais distante.
	_put(&"extraction", &"extraction", _farthest_from_base())
	_place_landmarks()
	_place_scrap_zones()
	_mark_pin_masks()
	return true


# Marcos espalhados: do mais distante da base para o mais próximo,
# evitando quadras vizinhas de outro marco quando possível.
func _place_landmarks() -> void:
	var max_count := mini(_profile.landmark_max, _profile.landmark_names.size())
	var count := _rng.range_int(_profile.landmark_min, max_count)
	var by_distance := free_regions.duplicate()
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
	for r in free_regions:
		max_d = maxf(max_d, _dist(r))
	for i in _profile.scrap_zone_count:
		var total := 0.0
		for r in free_regions:
			total += pow(_dist(r) / max_d, 2.0)
		var roll := _rng.next_float() * total
		var chosen := free_regions[free_regions.size() - 1]
		for r in free_regions:
			roll -= pow(_dist(r) / max_d, 2.0)
			if roll <= 0.0:
				chosen = r
				break
		_put(StringName("scrap_%d" % (i + 1)), &"scrap", chosen)


func _put(anchor_name: StringName, kind: StringName, region: Rect2i) -> Vector2i:
	free_regions.erase(region)
	var footprint := _footprint(region)
	_fill(footprint.grow(1), SkeletonCell.Type.PIN)
	_fill(footprint, SkeletonCell.Type.ANCHOR)
	for p in _points(footprint):
		_grid.cell(p.x, p.y).anchor_name = anchor_name
	_carve_access(footprint, region)
	var center := _center(region)
	anchors.append({"name": anchor_name, "kind": kind, "cell": center})
	return center


# Acesso PIN reto do pátio até a borda da quadra mais próxima que dá para
# a calçada (a borda colada no limite do mapa não tem calçada).
func _carve_access(footprint: Rect2i, region: Rect2i) -> void:
	var mid := footprint.position + footprint.size / 2
	var options: Array[Rect2i] = []
	if region.position.y > 0:
		options.append(Rect2i(mid.x, region.position.y, 1, footprint.position.y - region.position.y))
	if region.end.x < _grid.width:
		options.append(Rect2i(footprint.end.x, mid.y, region.end.x - footprint.end.x, 1))
	if region.end.y < _grid.height:
		options.append(Rect2i(mid.x, footprint.end.y, 1, region.end.y - footprint.end.y))
	if region.position.x > 0:
		options.append(Rect2i(region.position.x, mid.y, footprint.position.x - region.position.x, 1))
	var best := options[0]
	for o in options:
		if o.get_area() < best.get_area():
			best = o
	_fill(best, SkeletonCell.Type.PIN)


func _fill(area: Rect2i, type: SkeletonCell.Type) -> void:
	for p in _points(area):
		var c := _grid.cell(p.x, p.y)
		if type == SkeletonCell.Type.ANCHOR or c.type == SkeletonCell.Type.BLOCK:
			c.type = type


func _mark_pin_masks() -> void:
	for y in _grid.height:
		for x in _grid.width:
			if _grid.cell(x, y).type == SkeletonCell.Type.PIN:
				_grid.cell(x, y).forbidden = _forbidden_mask(x, y)


# Vizinhos intocáveis para o WFC: âncora e fora do mapa.
func _forbidden_mask(x: int, y: int) -> int:
	var mask := 0
	for d in SkeletonCell.DIRS:
		var n := Vector2i(x, y) + d
		if not _grid.in_bounds(n.x, n.y) or _grid.cell(n.x, n.y).type == SkeletonCell.Type.ANCHOR:
			mask |= SkeletonCell.bit_for(d)
	return mask


func _points(area: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			out.append(Vector2i(x, y))
	return out


func _closest_to(point: Vector2i) -> Rect2i:
	var best := free_regions[0]
	for r in free_regions:
		if _center(r).distance_to(point) < _center(best).distance_to(point):
			best = r
	return best


func _farthest_from_base() -> Rect2i:
	var best := free_regions[0]
	for r in free_regions:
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


# Distâncias usam o centro da âncora que a quadra receberia, o mesmo
# ponto publicado em anchors[].cell.
func _center(r: Rect2i) -> Vector2i:
	var footprint := _footprint(r)
	return footprint.position + footprint.size / 2


func _footprint(region: Rect2i) -> Rect2i:
	var size := Vector2i(_profile.anchor_size, _profile.anchor_size)
	return Rect2i(region.position + (region.size - size) / 2, size)
