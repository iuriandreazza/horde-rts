# tests/test_lots.gd
# M2-01b2: lotes no esqueleto e prédios como sala única no WFC.
extends "res://tests/skeleton_checks.gd"

const Adjacency := preload("res://src/sim/map/adjacency.gd")
const LotMasks := preload("res://src/sim/map/lot_masks.gd")
const SkeletonLots := preload("res://src/sim/map/skeleton_lots.gd")
const WfcSolver := preload("res://src/sim/map/wfc_solver.gd")
const MapModule := preload("res://src/data/map/module.gd")

const SEED_FIRST := 2000
const SEED_COUNT := 20
const WFC_SEEDS: Array[int] = [42, 7, 1234]

var _adj: Adjacency = Adjacency.new(Adjacency.load_dir("res://src/data/map/modules"))


func test_perfil_de_lote_invalido_e_recusado() -> bool:
	check(_profile.validation_errors().is_empty(), "perfil padrão válido")
	var cases := {"lot_setback": 0, "lot_min": 4, "lot_max": 10}
	for field: String in cases:
		var p: BlockProfile = _profile.duplicate()
		p.set(field, cases[field])
		check(not p.validation_errors().is_empty(), "%s=%d deveria ser recusado" % [field, cases[field]])
	return true


func test_lotes_deterministicos() -> bool:
	var a := _make_gen(42).lots()
	var b := _make_gen(42).lots()
	assert_eq(a.lot_ids, b.lot_ids, "mesmo seed: lotes idênticos")
	assert_eq(a.doors, b.doors, "mesmo seed: portas idênticas")
	check(a.lot_ids != _make_gen(43).lots().lot_ids, "seeds diferentes: lotes diferentes")
	return true


func test_predios_retangulares_recuados_com_porta() -> bool:
	for s in range(SEED_FIRST, SEED_FIRST + SEED_COUNT):
		var gen := _make_gen(s)
		var lots := gen.lots()
		check(lots.buildings.size() > 0, "seed %d: nenhum prédio" % s)
		assert_eq(lots.doors.size(), lots.buildings.size(), "seed %d: uma porta por prédio" % s)
		for id in lots.buildings.size():
			_check_building(gen, id, s)
	return true


func test_wfc_com_lotes_gera_sala_unica_por_predio() -> bool:
	var solver := WfcSolver.new(_adj)
	var masks := LotMasks.new(_adj)
	for s in WFC_SEEDS:
		var gen := _make_gen(s)
		var allowed := masks.build(gen.grid(), gen.lots())
		for region in gen.block_regions():
			var result := solver.solve_block(gen.grid(), region, s, allowed)
			check(result.ok, "seed %d: quadra %s sem solução com lotes" % [s, str(region)])
			if result.ok:
				_check_rooms(gen.lots(), result, s)
	return true


func _check_building(gen: SkeletonGen, id: int, s: int) -> void:
	var f: Rect2i = gen.lots().buildings[id]
	var label := "seed %d prédio %s" % [s, str(f)]
	var max_side := _profile.lot_max - 2 * _profile.lot_setback
	check(f.size.x >= SkeletonLots.MIN_SIDE and f.size.y >= SkeletonLots.MIN_SIDE, "%s: lado < 3" % label)
	check(f.size.x <= max_side and f.size.y <= max_side, "%s: maior que o lote" % label)
	var ring := f.grow(_profile.lot_setback)
	for y in range(ring.position.y, ring.end.y):
		for x in range(ring.position.x, ring.end.x):
			check(gen.cell(x, y).type == SkeletonCell.Type.BLOCK, "%s: recuo invadido em (%d,%d)" % [label, x, y])
			var other := gen.lots().lot_at(x, y)
			check(other == id or other == SkeletonLots.YARD, "%s: encosta em outro lote" % label)
	var d: Vector3i = gen.lots().doors[id]
	var p := Vector2i(d.x, d.y)
	check(f.has_point(p) and not f.has_point(p + SkeletonCell.DIRS[d.z]), "%s: porta fora da fachada" % label)
	var corner := (p.x == f.position.x or p.x == f.end.x - 1) and (p.y == f.position.y or p.y == f.end.y - 1)
	check(not corner, "%s: porta no canto" % label)


func _check_rooms(lots: SkeletonLots, result: WfcSolver.Result, s: int) -> void:
	var r := result.region
	var doors := {}
	for d in lots.doors:
		doors[Vector2i(d.x, d.y)] = d.z
	for i in result.variants.size():
		var v := result.variants[i]
		var p := r.position + Vector2i(i % r.size.x, i / r.size.x)
		var id := lots.lot_at(p.x, p.y)
		if v == WfcSolver.FIXED or id == SkeletonLots.UNPLANNED:
			continue
		var surface := _adj.modules[_adj.variant_module[v]].surface
		if id == SkeletonLots.YARD:
			check(surface == MapModule.SurfaceType.OPEN, "seed %d: pátio %s não é aberto" % [s, str(p)])
			continue
		check(surface == MapModule.SurfaceType.INTERIOR, "seed %d: prédio %s não é interior" % [s, str(p)])
		for dir in 4:
			var n := p + SkeletonCell.DIRS[dir]
			var sock := _adj.socket(v, dir)
			if lots.lot_at(n.x, n.y) == id:
				check(sock == MapModule.Socket.OPEN, "seed %d: parede interna em %s" % [s, str(p)])
			else:
				check(sock in LotMasks.FACADE, "seed %d: fachada inválida em %s" % [s, str(p)])
		if doors.has(p):
			check(_adj.socket(v, doors[p]) == MapModule.Socket.DOOR, "seed %d: porta ausente em %s" % [s, str(p)])
