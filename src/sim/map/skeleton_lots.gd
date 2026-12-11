# src/sim/map/skeleton_lots.gd
# Estágio 1, parte C: lotes. Divide cada quadra livre em lotes retangulares
# e põe um prédio retangular recuado em cada um, com uma porta fixa. Sem
# isto o WFC célula a célula gera prédios em forma de labirinto (M2-01b,
# seção 7). Não altera a grade: emite uma camada por célula.
class_name SkeletonLots
extends RefCounted

const SkeletonCell := preload("res://src/sim/map/skeleton_cell.gd")
const SkeletonGrid := preload("res://src/sim/map/skeleton_grid.gd")
const SeededRNG := preload("res://src/sim/seeded_rng.gd")
const BlockProfile := preload("res://src/data/map/block_profile.gd")

# Fora das quadras (rua, calçada): sem restrição de lote.
const UNPLANNED := -2
# Quadra planejada, fora de prédio: pátio.
const YARD := -1
# Lado mínimo de prédio: cada fachada precisa de uma célula fora do canto
# para a porta, e nenhum módulo de canto tem porta.
const MIN_SIDE := 3

# Por célula da grade (y * width + x): UNPLANNED, YARD ou id do prédio.
var lot_ids := PackedInt32Array()
var buildings: Array[Rect2i] = []
# Por prédio: (x, y, dir), dir indexa SkeletonCell.DIRS e aponta para fora.
var doors: Array[Vector3i] = []

var _grid: SkeletonGrid
var _profile: BlockProfile
var _rng: SeededRNG


func _init(grid: SkeletonGrid, profile: BlockProfile, rng: SeededRNG) -> void:
	_grid = grid
	_profile = profile
	_rng = rng


func plan(regions: Array[Rect2i]) -> void:
	lot_ids.resize(_grid.width * _grid.height)
	lot_ids.fill(UNPLANNED)
	for region in regions:
		_mark_yard(region)
		for lot in _split(region):
			_place_building(lot, region)


func lot_at(x: int, y: int) -> int:
	return lot_ids[y * _grid.width + x]


func _mark_yard(region: Rect2i) -> void:
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			if _grid.cell(x, y).type == SkeletonCell.Type.BLOCK:
				lot_ids[y * _grid.width + x] = YARD


# Corta o lado maior até todo lote ficar <= lot_max. Cada corte deixa
# >= lot_min de cada lado (BlockProfile garante lot_max+1 >= 2*lot_min).
func _split(region: Rect2i) -> Array[Rect2i]:
	var done: Array[Rect2i] = []
	var pending: Array[Rect2i] = [region]
	while not pending.is_empty():
		var r: Rect2i = pending.pop_back()
		var horizontal := r.size.x >= r.size.y
		var side := r.size.x if horizontal else r.size.y
		if side <= _profile.lot_max:
			done.append(r)
			continue
		var cut := _rng.range_int(_profile.lot_min, side - _profile.lot_min)
		if horizontal:
			pending.append(Rect2i(r.position, Vector2i(cut, r.size.y)))
			pending.append(Rect2i(r.position.x + cut, r.position.y, r.size.x - cut, r.size.y))
		else:
			pending.append(Rect2i(r.position, Vector2i(r.size.x, cut)))
			pending.append(Rect2i(r.position.x, r.position.y + cut, r.size.x, r.size.y - cut))
	return done


func _place_building(lot: Rect2i, region: Rect2i) -> void:
	var footprint := _clear_of_fixed(lot.grow(-_profile.lot_setback))
	if footprint.size.x < MIN_SIDE or footprint.size.y < MIN_SIDE:
		return
	var id := buildings.size()
	buildings.append(footprint)
	for y in range(footprint.position.y, footprint.end.y):
		for x in range(footprint.position.x, footprint.end.x):
			lot_ids[y * _grid.width + x] = id
	doors.append(_pick_door(footprint, region))


# Beco ou pino dentro do lote: fica com a maior fatia do prédio de um lado
# do retângulo envolvente dos obstáculos, mantendo o recuo. Aproximação
# conservadora (beco em L pode descartar um lote aproveitável); sem fatia,
# devolve Rect2i vazio e o lote vira pátio.
func _clear_of_fixed(footprint: Rect2i) -> Rect2i:
	var blocked := _fixed_bounds(footprint.grow(_profile.lot_setback))
	if not blocked.has_area():
		return footprint
	var b := blocked.grow(_profile.lot_setback)
	var f := footprint
	var slices: Array[Rect2i] = [
		Rect2i(f.position.x, f.position.y, f.size.x, b.position.y - f.position.y),
		Rect2i(f.position.x, b.end.y, f.size.x, f.end.y - b.end.y),
		Rect2i(f.position.x, f.position.y, b.position.x - f.position.x, f.size.y),
		Rect2i(b.end.x, f.position.y, f.end.x - b.end.x, f.size.y),
	]
	var best := Rect2i()
	for s in slices:
		if s.size.x < MIN_SIDE or s.size.y < MIN_SIDE or s.get_area() <= best.get_area():
			continue
		if not _fixed_bounds(s.grow(_profile.lot_setback)).has_area():
			best = s
	return best


# Retângulo envolvente das células não-BLOCK ou fora do mapa em r (vazio se não houver).
func _fixed_bounds(r: Rect2i) -> Rect2i:
	var bounds := Rect2i()
	var found := false
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if _grid.in_bounds(x, y) and _grid.cell(x, y).type == SkeletonCell.Type.BLOCK:
				continue
			var cell := Rect2i(x, y, 1, 1)
			bounds = cell if not found else bounds.merge(cell)
			found = true
	return bounds


# Porta na fachada mais próxima da calçada, fora dos cantos. Lado de quadra
# encostado na borda do mapa não tem calçada e é ignorado. Empates
# sorteados pelo RNG.
func _pick_door(f: Rect2i, region: Rect2i) -> Vector3i:
	# Folga até a borda da quadra, na ordem de SkeletonCell.DIRS (N, E, S, W).
	var gaps: Array[int] = [
		f.position.y - region.position.y, region.end.x - f.end.x,
		region.end.y - f.end.y, f.position.x - region.position.x,
	]
	var on_map_edge: Array[bool] = [
		region.position.y == 0, region.end.x == _grid.width,
		region.end.y == _grid.height, region.position.x == 0,
	]
	for dir in 4:
		if on_map_edge[dir]:
			gaps[dir] = _grid.width + _grid.height
	var closest: int = gaps.min()
	var nearest: Array[int] = []
	for dir in 4:
		if gaps[dir] == closest:
			nearest.append(dir)
	var dir := nearest[_rng.range_int(0, nearest.size() - 1)]
	var x := _rng.range_int(f.position.x + 1, f.end.x - 2)
	var y := _rng.range_int(f.position.y + 1, f.end.y - 2)
	match dir:
		0:
			y = f.position.y
		1:
			x = f.end.x - 1
		2:
			y = f.end.y - 1
		3:
			x = f.position.x
	return Vector3i(x, y, dir)
