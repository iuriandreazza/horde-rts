# src/sim/map/skeleton_gen.gd
# Estágio 1 da geração procedural: planta do quarteirão antes do WFC.
# Orquestra ruas/quadras/becos (SkeletonStreets) e âncoras/pinos
# (SkeletonAnchors). Determinístico por seed (M2-01a).
class_name SkeletonGen
extends RefCounted

# Dependências por caminho: o runner de testes roda em checkout limpo,
# sem o cache de classes globais do editor (CI headless).
const SkeletonCell := preload("res://src/sim/map/skeleton_cell.gd")
const SkeletonGrid := preload("res://src/sim/map/skeleton_grid.gd")
const SkeletonStreets := preload("res://src/sim/map/skeleton_streets.gd")
const SkeletonAnchors := preload("res://src/sim/map/skeleton_anchors.gd")
const SeededRNG := preload("res://src/sim/seeded_rng.gd")
const BlockProfile := preload("res://src/data/map/block_profile.gd")

var profile: BlockProfile
var anchors: Array[Dictionary] = []

var _grid: SkeletonGrid
var _regions: Array[Rect2i] = []


func generate(seed_value: int) -> void:
	if not profile.is_partitionable():
		push_error("SkeletonGen: BlockProfile nao particionavel (block_max+1 < 2*block_min+corredor)")
		return
	var rng := SeededRNG.new(seed_value)
	_grid = SkeletonGrid.new(profile.map_width, profile.map_height)
	_regions = SkeletonStreets.new(_grid, profile, rng).build()
	anchors = SkeletonAnchors.new(_grid, profile, rng).place(_regions)


func cell(x: int, y: int) -> SkeletonCell:
	return _grid.cell(x, y)


func grid_size() -> Vector2i:
	return Vector2i(_grid.width, _grid.height)


func block_regions() -> Array[Rect2i]:
	return _regions
