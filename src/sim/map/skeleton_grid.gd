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


func cell(x: int, y: int) -> SkeletonCell:
	return _cells[y * width + x]


func cell_at(index: int) -> SkeletonCell:
	return _cells[index]


func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < width and y < height
