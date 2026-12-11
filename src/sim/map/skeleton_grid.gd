# src/sim/map/skeleton_grid.gd
# Grade de SkeletonCell compartilhada pelas etapas do estágio 1.
class_name SkeletonGrid
extends RefCounted

const SkeletonCell := preload("res://src/sim/map/skeleton_cell.gd")

var width: int
var height: int
var _cells: Array[SkeletonCell] = []


func _init(w: int, h: int) -> void:
	width = w
	height = h
	_cells.resize(w * h)
	for i in _cells.size():
		_cells[i] = SkeletonCell.new()


# Fora da grade: erro e null, nunca a célula de outra linha (o índice
# linear faria x == width cair em (0, y + 1) sem aviso).
func cell(x: int, y: int) -> SkeletonCell:
	if not in_bounds(x, y):
		push_error("SkeletonGrid.cell fora da grade: (%d, %d)" % [x, y])
		return null
	return _cells[y * width + x]


func cell_at(index: int) -> SkeletonCell:
	return _cells[index]


func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < width and y < height


# Tipo da célula logo fora do meio do lado dir (índice de SkeletonCell.DIRS)
# da região, ou -1 fora do mapa. Os lados de quadra são uniformes (calçada
# inteira, cordão inteiro ou borda do mapa), então o meio representa o lado.
func outside_type(region: Rect2i, dir: int) -> int:
	var mid := region.position + region.size / 2
	var p: Vector2i
	match dir:
		0:
			p = Vector2i(mid.x, region.position.y - 1)
		1:
			p = Vector2i(region.end.x, mid.y)
		2:
			p = Vector2i(mid.x, region.end.y)
		_:
			p = Vector2i(region.position.x - 1, mid.y)
	return cell(p.x, p.y).type if in_bounds(p.x, p.y) else -1
