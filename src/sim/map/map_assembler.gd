# src/sim/map/map_assembler.gd
# Junta esqueleto e soluções do WFC num GeneratedMap: módulo, rotação,
# superfície, caminhável e faces bloqueadas por célula, mais as âncoras.
class_name MapAssembler
extends RefCounted

const Adjacency := preload("res://src/sim/map/adjacency.gd")
const GeneratedMap := preload("res://src/sim/map/generated_map.gd")
const MapModule := preload("res://src/data/map/module.gd")
const SkeletonCell := preload("res://src/sim/map/skeleton_cell.gd")
const SkeletonGen := preload("res://src/sim/map/skeleton_gen.gd")
const WfcSolver := preload("res://src/sim/map/wfc_solver.gd")

const S := MapModule.Socket
# Parede, janela e muro: a face não se atravessa (janela se quebra em
# gameplay, mas não é rota de pathing do mapa gerado).
const BLOCKING: Array[int] = [S.WALL, S.WINDOW, S.CLOSED]

var _adj: Adjacency


func _init(adjacency: Adjacency) -> void:
	_adj = adjacency


func assemble(gen: SkeletonGen, results: Array[WfcSolver.Result]) -> GeneratedMap:
	var size := gen.grid_size()
	var map := GeneratedMap.new(size.x, size.y)
	for y in size.y:
		for x in size.x:
			_fill_fixed(map, map.index(Vector2i(x, y)), gen.cell(x, y).type)
	for result in results:
		_fill_block(map, result)
	map.anchors = _anchor_table(gen.anchors)
	return map


func _fill_fixed(map: GeneratedMap, i: int, type: SkeletonCell.Type) -> void:
	match type:
		SkeletonCell.Type.ALLEY:
			map.surfaces[i] = MapModule.SurfaceType.ALLEY
		SkeletonCell.Type.ANCHOR:
			map.surfaces[i] = MapModule.SurfaceType.INTERIOR
		_:
			map.surfaces[i] = MapModule.SurfaceType.OPEN
	var walk := type != SkeletonCell.Type.ANCHOR and type != SkeletonCell.Type.RUBBLE \
		and type != SkeletonCell.Type.BLOCK
	map.walkable[i] = 1 if walk else 0


func _fill_block(map: GeneratedMap, result: WfcSolver.Result) -> void:
	var r := result.region
	for k in result.variants.size():
		var v := result.variants[k]
		if v == WfcSolver.FIXED:
			continue
		var i := map.index(r.position + Vector2i(k % r.size.x, k / r.size.x))
		var m := _adj.variant_module[v]
		map.module_ids[i] = m
		map.rotations[i] = _adj.variant_rotation[v]
		map.surfaces[i] = _adj.modules[m].surface
		map.walkable[i] = 1
		var bits := 0
		for dir in 4:
			if _adj.socket(v, dir) in BLOCKING:
				bits |= 1 << dir
		map.blocked_faces[i] = bits


# Formato do contrato: base/extraction são células; landmarks e scrap,
# listas. spawn_points fica vazio: nenhum estágio os produz (spawner M2-05).
static func _anchor_table(list: Array[Dictionary]) -> Dictionary:
	var table := {"landmarks": [], "scrap": [], "spawn_points": []}
	for a in list:
		match a["kind"]:
			&"base", &"extraction":
				table[String(a["kind"])] = a["cell"]
			&"landmark":
				table["landmarks"].append(a["cell"])
			&"scrap":
				table["scrap"].append(a["cell"])
	return table
