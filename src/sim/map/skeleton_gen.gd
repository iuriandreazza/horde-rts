# src/sim/map/skeleton_gen.gd
# Estágio 1 da geração procedural: planta do quarteirão antes do WFC.
# Orquestra ruas e quadras, âncoras e pinos, cordões de escombro entre base
# e extração, becos nas quadras livres e por fim lotes em todas as quadras
# (desviando de âncora, pino e beco).
# Determinístico por seed (M2-01a).
class_name SkeletonGen
extends RefCounted

# Dependências por caminho: o runner de testes roda em checkout limpo,
# sem o cache de classes globais do editor (CI headless).
const SkeletonCell := preload("res://src/sim/map/skeleton_cell.gd")
const SkeletonGrid := preload("res://src/sim/map/skeleton_grid.gd")
const SkeletonStreets := preload("res://src/sim/map/skeleton_streets.gd")
const SkeletonAnchors := preload("res://src/sim/map/skeleton_anchors.gd")
const SkeletonLots := preload("res://src/sim/map/skeleton_lots.gd")
const SkeletonCordons := preload("res://src/sim/map/skeleton_cordons.gd")
const SeededRNG := preload("res://src/sim/seeded_rng.gd")
const BlockProfile := preload("res://src/data/map/block_profile.gd")

var profile: BlockProfile
var anchors: Array[Dictionary] = []
var cordons: Array[Dictionary] = []

var _grid: SkeletonGrid
var _regions: Array[Rect2i] = []
var _lots: SkeletonLots


# Retorna false (com push_error) se não foi possível gerar; nesse caso
# grade, quadras e âncoras ficam vazias e não devem ser lidas.
func generate(seed_value: int) -> bool:
	_grid = null
	_regions = []
	_lots = null
	anchors = []
	cordons = []
	var errors := profile.validation_errors()
	if not errors.is_empty():
		push_error("SkeletonGen: BlockProfile invalido: %s" % ", ".join(errors))
		return false
	var rng := SeededRNG.new(seed_value)
	var grid := SkeletonGrid.new(profile.map_width, profile.map_height)
	var streets := SkeletonStreets.new(grid, profile, rng)
	var regions := streets.build()
	var placer := SkeletonAnchors.new(grid, profile, rng)
	if not placer.place(regions):
		return false
	var cordon_layer := SkeletonCordons.new(grid, profile, rng)
	cordon_layer.place(_anchor_cell(placer.anchors, &"base"),
			_anchor_cell(placer.anchors, &"extraction"),
			streets.vertical_starts, streets.horizontal_starts)
	streets.carve_alleys(placer.free_regions)
	var lots := SkeletonLots.new(grid, profile, rng)
	lots.plan(regions)
	_grid = grid
	_lots = lots
	_regions = regions
	anchors = placer.anchors
	cordons = cordon_layer.cordons
	return true


static func _anchor_cell(list: Array[Dictionary], kind: StringName) -> Vector2i:
	for a in list:
		if a["kind"] == kind:
			return a["cell"]
	push_error("SkeletonGen: âncora %s ausente" % kind)
	return Vector2i.ZERO


func cell(x: int, y: int) -> SkeletonCell:
	return _grid.cell(x, y)


# Leitura para o estágio 2 (WFC); o WFC não escreve no esqueleto.
func grid() -> SkeletonGrid:
	return _grid


func lots() -> SkeletonLots:
	return _lots


func grid_size() -> Vector2i:
	return Vector2i(_grid.width, _grid.height)


func block_regions() -> Array[Rect2i]:
	return _regions
