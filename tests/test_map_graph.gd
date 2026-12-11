# tests/test_map_graph.gd
# M2-01c (parte 1): GeneratedMap, montagem e consultas de grafo.
extends "res://tests/skeleton_checks.gd"

const Adjacency := preload("res://src/sim/map/adjacency.gd")
const GeneratedMap := preload("res://src/sim/map/generated_map.gd")
const LotMasks := preload("res://src/sim/map/lot_masks.gd")
const MapAssembler := preload("res://src/sim/map/map_assembler.gd")
const MapGraph := preload("res://src/sim/map/map_graph.gd")
const MapModule := preload("res://src/data/map/module.gd")
const SeededRNG := preload("res://src/sim/seeded_rng.gd")
const WfcSolver := preload("res://src/sim/map/wfc_solver.gd")

const RANDOM_GRIDS := 60
const RANDOM_SIZE := 6

var _adj: Adjacency = Adjacency.new(Adjacency.load_dir("res://src/data/map/modules"))


func test_face_bloqueada_impede_passo() -> bool:
	var map := _open_map(2, 1)
	assert_eq(map.step(0, 1), 1, "faces livres: passa")
	map.blocked_faces[1] = 1 << 3
	assert_eq(map.step(0, 1), -1, "face W do vizinho bloqueada")
	assert_eq(MapGraph.distances(map, 0)[1], MapGraph.UNREACHED, "BFS respeita a face")
	map.blocked_faces[1] = 0
	map.blocked_faces[0] = 1 << 1
	assert_eq(map.step(0, 1), -1, "face E da própria célula bloqueada")
	return true


func test_cortes_em_corredor_entre_salas() -> bool:
	# Salas 2x2 nas pontas, corredor de 2 células só na linha 0.
	var map := _open_map(6, 2)
	map.walkable[map.index(Vector2i(2, 1))] = 0
	map.walkable[map.index(Vector2i(3, 1))] = 0
	var cuts := MapGraph.separating_cuts(map, 0, map.index(Vector2i(5, 1)))
	cuts.sort()
	assert_eq(cuts, PackedInt32Array([1, 2, 3, 4]), "articulações do corredor")
	assert_eq(MapGraph.separating_cuts(_open_map(3, 3), 0, 8).size(), 0, "grade aberta sem corte")
	return true


# Tarjan contra força bruta (remove cada célula e refaz a BFS).
func test_cortes_batem_com_forca_bruta() -> bool:
	var rng := SeededRNG.new(99)
	var compared := 0
	for g in RANDOM_GRIDS:
		var map := _open_map(RANDOM_SIZE, RANDOM_SIZE)
		for i in map.walkable.size():
			map.walkable[i] = 1 if rng.chance(0.75) else 0
		map.walkable[0] = 1
		var last := map.walkable.size() - 1
		map.walkable[last] = 1
		if MapGraph.distances(map, 0)[last] == MapGraph.UNREACHED:
			continue
		var cuts := MapGraph.separating_cuts(map, 0, last)
		cuts.sort()
		assert_eq(cuts, _brute_cuts(map, 0, last), "grade %d" % g)
		compared += 1
	check(compared >= RANDOM_GRIDS / 3, "só %d grades conexas comparadas" % compared)
	return true


func test_mapa_montado_tem_gargalo_em_cada_passagem() -> bool:
	var gen := _make_gen(42)
	var map := _assemble(gen)
	var from := MapGraph.nearest_walkable(map, map.anchors["base"])
	var to := MapGraph.nearest_walkable(map, map.anchors["extraction"])
	check(MapGraph.distances(map, from)[to] != MapGraph.UNREACHED, "extração alcançável")
	var cuts := MapGraph.separating_cuts(map, from, to)
	check(not gen.cordons.is_empty(), "seed 42 tem cordão")
	for c in gen.cordons:
		var step := Vector2i(1, 0) if c["vertical"] else Vector2i(0, 1)
		for k in _profile.corridor_width():
			check(map.index(c["gap"] + step * k) in cuts, "passagem %s fora dos cortes" % str(c["gap"] + step * k))
	return true


func test_montagem_reflete_esqueleto_e_sockets() -> bool:
	var gen := _make_gen(42)
	var map := _assemble(gen)
	assert_eq(map.anchors["landmarks"].size() + map.anchors["scrap"].size() + 2, gen.anchors.size(), "âncoras")
	for i in map.walkable.size():
		var t := gen.cell(i % map.width, i / map.width).type
		if t == SkeletonCell.Type.RUBBLE or t == SkeletonCell.Type.ANCHOR:
			check(map.walkable[i] == 0, "escombro/âncora caminhável em %d" % i)
		if t == SkeletonCell.Type.BLOCK:
			check(map.module_ids[i] != GeneratedMap.NO_MODULE, "quadra sem módulo em %d" % i)
			var wall := map.surfaces[i] == MapModule.SurfaceType.INTERIOR and map.blocked_faces[i] == 0
			check(not wall or _is_room_core(map, i), "interior sem faces em %d" % i)
	return true


func _is_room_core(map: GeneratedMap, i: int) -> bool:
	return _adj.modules[map.module_ids[i]].id == &"room" or _adj.modules[map.module_ids[i]].id == &"room_street_door"


func _assemble(gen: SkeletonGen) -> GeneratedMap:
	var allowed := LotMasks.new(_adj).build(gen.grid(), gen.lots())
	var solver := WfcSolver.new(_adj)
	var results: Array[WfcSolver.Result] = []
	for region in gen.block_regions():
		var r := solver.solve_block(gen.grid(), region, 42, allowed)
		check(r.ok, "quadra %s sem solução" % str(region))
		results.append(r)
	return MapAssembler.new(_adj).assemble(gen, results)


func _open_map(w: int, h: int) -> GeneratedMap:
	var map := GeneratedMap.new(w, h)
	map.walkable.fill(1)
	return map


func _brute_cuts(map: GeneratedMap, from: int, to: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in map.walkable.size():
		if i == from or i == to or not map.walkable[i]:
			continue
		map.walkable[i] = 0
		if MapGraph.distances(map, from)[to] == MapGraph.UNREACHED:
			out.append(i)
		map.walkable[i] = 1
	return out
