# src/sim/map/skeleton_streets.gd
# Estágio 1, parte A: ruas em eixos irregulares, quadras e becos.
class_name SkeletonStreets
extends RefCounted

const SkeletonCell := preload("res://src/sim/map/skeleton_cell.gd")
const SkeletonGrid := preload("res://src/sim/map/skeleton_grid.gd")
const SeededRNG := preload("res://src/sim/seeded_rng.gd")
const BlockProfile := preload("res://src/data/map/block_profile.gd")

# Primeira coluna (vertical) ou linha (horizontal) de cada corredor.
var vertical_starts: Array[int] = []
var horizontal_starts: Array[int] = []

var _grid: SkeletonGrid
var _profile: BlockProfile
var _rng: SeededRNG


func _init(grid: SkeletonGrid, profile: BlockProfile, rng: SeededRNG) -> void:
	_grid = grid
	_profile = profile
	_rng = rng


func build() -> Array[Rect2i]:
	vertical_starts = corridor_starts(_grid.width)
	horizontal_starts = corridor_starts(_grid.height)
	_paint_corridors(vertical_starts, true)
	_paint_corridors(horizontal_starts, false)
	return _block_regions()


# Chamado depois das âncoras, só com quadras livres: âncora nunca corta beco.
func carve_alleys(regions: Array[Rect2i]) -> void:
	for region in regions:
		if _rng.chance(_profile.alley_chance):
			_carve_alley(region)


# Particiona o eixo em bloco, corredor, bloco, ..., bloco. Todo bloco cai
# em [block_min, block_max] por construção: cada escolha deixa sobra de
# pelo menos block_min. Pré-condição: BlockProfile.validation_errors() vazio.
func corridor_starts(length: int) -> Array[int]:
	var starts: Array[int] = []
	var corridor := _profile.corridor_width()
	var pos := 0
	while length - pos > _profile.block_max:
		var hi := mini(_profile.block_max, length - pos - corridor - _profile.block_min)
		pos += _rng.range_int(_profile.block_min, hi)
		starts.append(pos)
		pos += corridor
	return starts


func _paint_corridors(starts: Array[int], vertical: bool) -> void:
	var span := _grid.height if vertical else _grid.width
	for start in starts:
		for offset in _profile.corridor_width():
			var type := _corridor_type(offset)
			for t in span:
				var c := _grid.cell(start + offset, t) if vertical else _grid.cell(t, start + offset)
				# Rua vence calçada no cruzamento.
				if c.type != SkeletonCell.Type.STREET:
					c.type = type


func _corridor_type(offset: int) -> SkeletonCell.Type:
	var sw := _profile.sidewalk_width
	if offset < sw or offset >= sw + _profile.street_width:
		return SkeletonCell.Type.SIDEWALK
	return SkeletonCell.Type.STREET


func _block_regions() -> Array[Rect2i]:
	var visited := PackedByteArray()
	visited.resize(_grid.width * _grid.height)
	var regions: Array[Rect2i] = []
	for i in visited.size():
		if visited[i] or not _is_block_area(_grid.cell_at(i)):
			continue
		regions.append(_flood_region(i, visited))
	return regions


func _flood_region(start: int, visited: PackedByteArray) -> Rect2i:
	var w := _grid.width
	var rect := Rect2i(Vector2i(start % w, start / w), Vector2i(1, 1))
	var stack: Array[int] = [start]
	visited[start] = 1
	while not stack.is_empty():
		var idx: int = stack.pop_back()
		var c := Vector2i(idx % w, idx / w)
		rect = rect.merge(Rect2i(c, Vector2i.ONE))
		for d in SkeletonCell.DIRS:
			var n := c + d
			if not _grid.in_bounds(n.x, n.y):
				continue
			var nidx := n.y * w + n.x
			if visited[nidx] or not _is_block_area(_grid.cell_at(nidx)):
				continue
			visited[nidx] = 1
			stack.append(nidx)
	return rect


func _is_block_area(c: SkeletonCell) -> bool:
	return c.type != SkeletonCell.Type.STREET and c.type != SkeletonCell.Type.SIDEWALK


# Beco atravessado (corta a quadra de lado a lado) ou sem saída, largura
# 1..2. Só nasce se alguma ponta dá para calçada (borda do mapa e cordão
# não contam); o sem saída entra por uma ponta aberta. Atravessado exige as
# duas pontas abertas, senão viraria beco sem saída da largura da quadra.
func _carve_alley(region: Rect2i) -> void:
	var width := _rng.range_int(_profile.alley_min_width, _profile.alley_max_width)
	var through := _rng.chance(_profile.alley_through_chance)
	var horizontal := _rng.chance(_profile.alley_horizontal_chance)
	var along := region.size.x if horizontal else region.size.y
	var across_min := region.position.y if horizontal else region.position.x
	var across_max := (region.end.y if horizontal else region.end.x) - width
	var near_open := _grid.outside_type(region, 3 if horizontal else 0) == SkeletonCell.Type.SIDEWALK
	var far_open := _grid.outside_type(region, 1 if horizontal else 2) == SkeletonCell.Type.SIDEWALK
	if not near_open and not far_open:
		return
	var length := along
	if not (through and near_open and far_open):
		length = mini(_rng.range_int(_profile.alley_dead_end_min, _profile.alley_dead_end_max), along)
	var first := 0 if near_open else along - length
	# Margem de 1 célula das bordas laterais: beco colado na calçada viraria
	# calçada larga, não gargalo.
	var lane := _rng.range_int(across_min + 1, across_max - 1)
	for i in range(first, first + length):
		for k in width:
			var x := region.position.x + i if horizontal else lane + k
			var y := lane + k if horizontal else region.position.y + i
			var c := _grid.cell(x, y)
			if c.type == SkeletonCell.Type.BLOCK:
				c.type = SkeletonCell.Type.ALLEY
