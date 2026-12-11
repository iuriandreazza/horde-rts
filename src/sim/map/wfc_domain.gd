# src/sim/map/wfc_domain.gd
# Domínios do WFC de uma quadra: uma máscara de bits de variantes por célula
# livre (BLOCK). Células fixas do esqueleto entram só como restrição de
# borda. Propagação por fila: o domínio do vizinho é cortado pelo OR das
# variantes permitidas a partir da célula alterada.
class_name WfcDomain
extends RefCounted

const Adjacency := preload("res://src/sim/map/adjacency.gd")
const MapModule := preload("res://src/data/map/module.gd")
const SkeletonCell := preload("res://src/sim/map/skeleton_cell.gd")
const SkeletonGrid := preload("res://src/sim/map/skeleton_grid.gd")

const MAX_VARIANTS := 63
const FREE := -1

var region: Rect2i
# Máscara por célula da região (linha a linha); 0 = contradição.
var masks := PackedInt64Array()
# Opções por célula (popcount da máscara), mantido a cada mudança: a busca
# de menor entropia lê isto em vez de recontar bits (bench-mapgen.md).
var counts := PackedInt32Array()
# 1 = célula livre (BLOCK, o WFC decide); 0 = fixa do esqueleto.
var free_cells := PackedByteArray()

# false quando a tabela não cabe numa máscara de 64 bits: nada pode rodar.
var usable := false

var _adj: Adjacency
# _allowed[variant * 4 + dir] = máscara das variantes aceitas no lado dir.
var _allowed := PackedInt64Array()


func _init(adjacency: Adjacency) -> void:
	_adj = adjacency
	if _adj.variant_count() == 0 or _adj.variant_count() > MAX_VARIANTS:
		push_error("WfcDomain: %d variantes fora de [1, %d]" % [_adj.variant_count(), MAX_VARIANTS])
		return
	usable = true
	_allowed.resize(_adj.variant_count() * 4)
	for a in _adj.variant_count():
		for dir in 4:
			var mask := 0
			for b in _adj.variant_count():
				if _adj.fits(a, dir, b):
					mask |= 1 << b
			_allowed[a * 4 + dir] = mask


# Inicia os domínios da quadra a partir do esqueleto. allowed (opcional,
# uma máscara por célula da grade, ver LotMasks) restringe cada célula.
# Retorna false se alguma célula livre já nasce sem opção.
func reset(grid: SkeletonGrid, block: Rect2i, allowed := PackedInt64Array()) -> bool:
	region = block
	if not allowed.is_empty() and allowed.size() != grid.width * grid.height:
		push_error("WfcDomain: %d máscaras para grade %dx%d" % [allowed.size(), grid.width, grid.height])
		return false
	var n := block.get_area()
	masks.resize(n)
	counts.resize(n)
	free_cells.resize(n)
	var all := (1 << _adj.variant_count()) - 1
	for i in n:
		var p := _point(i)
		free_cells[i] = 1 if grid.cell(p.x, p.y).type == SkeletonCell.Type.BLOCK else 0
		masks[i] = _boundary_mask(grid, p, all) if free_cells[i] else 0
		if not allowed.is_empty():
			masks[i] &= allowed[p.y * grid.width + p.x]
		counts[i] = popcount(masks[i])
	for i in n:
		if free_cells[i] and masks[i] == 0:
			return false
	return true


func set_mask(i: int, mask: int) -> void:
	masks[i] = mask
	counts[i] = popcount(mask)


func is_free(i: int) -> bool:
	return free_cells[i] == 1


# Reduz vizinhos a partir das células da fila. false = contradição.
func propagate(queue: Array[int]) -> bool:
	while not queue.is_empty():
		var i: int = queue.pop_back()
		var p := _point(i)
		for dir in 4:
			var j := _index(p + SkeletonCell.DIRS[dir])
			if j < 0 or not is_free(j):
				continue
			var reduced := masks[j] & _support(masks[i], dir)
			if reduced == masks[j]:
				continue
			set_mask(j, reduced)
			if reduced == 0:
				return false
			queue.append(j)
	return true


static func popcount(mask: int) -> int:
	var count := 0
	while mask != 0:
		mask &= mask - 1
		count += 1
	return count


func _support(mask: int, dir: int) -> int:
	var out := 0
	var v := 0
	while mask != 0:
		if mask & 1:
			out |= _allowed[v * 4 + dir]
		mask >>= 1
		v += 1
	return out


# Mapeamento tipo do esqueleto -> socket fixo da borda.
func _boundary_mask(grid: SkeletonGrid, p: Vector2i, all: int) -> int:
	var mask := all
	for dir in 4:
		var n := p + SkeletonCell.DIRS[dir]
		var fixed := fixed_socket(grid, n)
		if fixed == FREE:
			continue
		for v in _adj.variant_count():
			if mask & (1 << v) and not _adj.fits_socket(v, dir, fixed):
				mask &= ~(1 << v)
	return mask


static func fixed_socket(grid: SkeletonGrid, n: Vector2i) -> int:
	if not grid.in_bounds(n.x, n.y):
		return MapModule.Socket.CLOSED
	match grid.cell(n.x, n.y).type:
		SkeletonCell.Type.BLOCK:
			return FREE
		SkeletonCell.Type.SIDEWALK:
			return MapModule.Socket.SIDEWALK
		SkeletonCell.Type.ALLEY, SkeletonCell.Type.PIN:
			return MapModule.Socket.YARD
	# STREET/ANCHOR nunca encostam numa quadra (BlockProfile exige calçada e
	# o pátio PIN cerca a âncora): nenhum módulo aceita, e a contradição
	# aparece em vez de um mapa errado.
	return MapModule.Socket.STREET


func _point(i: int) -> Vector2i:
	return region.position + Vector2i(i % region.size.x, i / region.size.x)


func _index(p: Vector2i) -> int:
	if not region.has_point(p):
		return -1
	var local := p - region.position
	return local.y * region.size.x + local.x
