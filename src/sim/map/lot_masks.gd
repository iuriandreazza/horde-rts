# src/sim/map/lot_masks.gd
# Traduz os lotes em variantes permitidas por célula para o WFC: cada
# prédio vira uma sala única (lados internos OPEN, fachada só WALL/WINDOW,
# exceto a porta fixa) e o resto da quadra vira pátio aberto. O WFC
# escolhe parede, janela e vitrine.
# Pátio sem muro (socket CLOSED) de propósito: muro solto fecha bolsões e
# sela portas; muro de divisa de lote fica para ticket próprio (backlog).
class_name LotMasks
extends RefCounted

const Adjacency := preload("res://src/sim/map/adjacency.gd")
const MapModule := preload("res://src/data/map/module.gd")
const SkeletonCell := preload("res://src/sim/map/skeleton_cell.gd")
const SkeletonGrid := preload("res://src/sim/map/skeleton_grid.gd")
const SkeletonLots := preload("res://src/sim/map/skeleton_lots.gd")

const S := MapModule.Socket
const FACADE: Array[int] = [S.WALL, S.WINDOW]
const NO_DOOR := -1

var _adj: Adjacency
# Máscara por papel de célula; poucos papéis distintos, muitas células.
var _cache := {}


func _init(adjacency: Adjacency) -> void:
	_adj = adjacency


# Uma máscara por célula da grade (y * width + x); todas as variantes
# onde o lote não restringe.
func build(grid: SkeletonGrid, lots: SkeletonLots) -> PackedInt64Array:
	var all := (1 << _adj.variant_count()) - 1
	var out := PackedInt64Array()
	out.resize(grid.width * grid.height)
	out.fill(all)
	var door_at := {}
	for id in lots.doors.size():
		var d := lots.doors[id]
		door_at[Vector2i(d.x, d.y)] = d.z
	for y in grid.height:
		for x in grid.width:
			var id := lots.lot_at(x, y)
			if id == SkeletonLots.UNPLANNED:
				continue
			if id == SkeletonLots.YARD:
				out[y * grid.width + x] = _yard_mask()
			else:
				var p := Vector2i(x, y)
				out[y * grid.width + x] = _room_mask(_facade_bits(lots, p, id), door_at.get(p, NO_DOOR))
	return out


func _facade_bits(lots: SkeletonLots, p: Vector2i, id: int) -> int:
	var bits := 0
	for dir in 4:
		var n := p + SkeletonCell.DIRS[dir]
		if lots.lot_at(n.x, n.y) != id:
			bits |= 1 << dir
	return bits


func _yard_mask() -> int:
	return _cached(-1, func(v: int) -> bool: return _fits_yard(v))


func _fits_yard(v: int) -> bool:
	if _surface(v) != MapModule.SurfaceType.OPEN:
		return false
	for dir in 4:
		if _adj.socket(v, dir) == S.CLOSED:
			return false
	return true


func _room_mask(facade: int, door_dir: int) -> int:
	var key := facade | (door_dir + 1) << 4
	return _cached(key, func(v: int) -> bool: return _fits_room(v, facade, door_dir))


func _fits_room(v: int, facade: int, door_dir: int) -> bool:
	if _surface(v) != MapModule.SurfaceType.INTERIOR:
		return false
	for dir in 4:
		var s := _adj.socket(v, dir)
		if not facade & (1 << dir):
			if s != S.OPEN:
				return false
		elif dir == door_dir:
			if s != S.DOOR:
				return false
		elif s not in FACADE:
			return false
	return true


func _cached(key: int, accepts: Callable) -> int:
	if not _cache.has(key):
		var mask := 0
		for v in _adj.variant_count():
			if accepts.call(v):
				mask |= 1 << v
		_cache[key] = mask
	return _cache[key]


func _surface(v: int) -> int:
	return _adj.modules[_adj.variant_module[v]].surface
