# tests/test_skeleton_gen.gd
# M2-01a: determinismo, contagem de marcos, alcançabilidade, tamanho de
# quadras, largura de becos e pinos com vizinhança proibida.
#
# extends/preload por caminho de propósito: o runner roda em checkout limpo,
# sem o cache de classes globais do editor.
extends "res://tests/sim_test.gd"

const SkeletonGen := preload("res://src/sim/map/skeleton_gen.gd")
const BlockProfile := preload("res://src/data/map/block_profile.gd")
const SkeletonCell := preload("res://src/sim/map/skeleton_cell.gd")

const PROFILE_PATH := "res://src/data/map/block_profile.tres"
const SEED_A := 42
const SEED_B := 43

const DIRS: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0),
]

var _profile: BlockProfile


func _setup() -> void:
	_profile = load(PROFILE_PATH)


func _make_gen(seed_value: int) -> SkeletonGen:
	var gen := SkeletonGen.new()
	gen.profile = _profile
	gen.generate(seed_value)
	return gen


func test_determinismo_mesmo_seed() -> void:
	_setup()
	var a := _make_gen(SEED_A)
	var b := _make_gen(SEED_A)
	var size := a.grid_size()
	assert_eq(size, Vector2i(128, 128), "tamanho da grade")
	var same := true
	for y in size.y:
		for x in size.x:
			var ca := a.cell(x, y)
			var cb := b.cell(x, y)
			if ca.type != cb.type or ca.anchor_name != cb.anchor_name or ca.forbidden != cb.forbidden:
				same = false
				break
		if not same:
			break
	assert_true(same, "mesmo seed deve produzir esqueleto idêntico célula por célula")
	assert_eq(a.anchors, b.anchors, "lista de âncoras idêntica")


func test_seeds_diferentes_produzem_esqueletos_diferentes() -> void:
	_setup()
	var a := _make_gen(SEED_A)
	var b := _make_gen(SEED_B)
	var different := false
	for y in a.grid_size().y:
		for x in a.grid_size().x:
			if a.cell(x, y).type != b.cell(x, y).type:
				different = true
				break
		if different:
			break
	assert_true(different, "seeds diferentes devem produzir esqueletos diferentes")


func test_contagem_de_ancoras() -> void:
	_setup()
	var gen := _make_gen(SEED_A)
	var landmarks := 0
	var bases := 0
	var extractions := 0
	var scraps := 0
	for anchor in gen.anchors:
		match anchor["kind"]:
			&"landmark":
				landmarks += 1
			&"base":
				bases += 1
			&"extraction":
				extractions += 1
			&"scrap":
				scraps += 1
	assert_eq(bases, 1, "exatamente uma base")
	assert_eq(extractions, 1, "exatamente um ponto de extração")
	assert_true(landmarks >= _profile.landmark_min and landmarks <= _profile.landmark_max,
		"marcos entre %d e %d (veio %d)" % [_profile.landmark_min, _profile.landmark_max, landmarks])
	assert_eq(scraps, _profile.scrap_zone_count, "zonas de sucata")


func test_todas_ancoras_alcanaveis() -> void:
	_setup()
	var gen := _make_gen(SEED_A)
	var size := gen.grid_size()
	# O centro da âncora é cercado pela própria footprint: o flood fill
	# parte de uma célula caminhável do anel (distância 2 do centro).
	var start := _walkable_ring_cell(gen, _anchor_of_kind(gen, &"base"))
	var reachable := _flood_fill(gen, start)
	for anchor in gen.anchors:
		var c: Vector2i = anchor["cell"]
		var ok := false
		for d in DIRS:
			var n := c + d * 2
			if n.x >= 0 and n.y >= 0 and n.x < size.x and n.y < size.y:
				if reachable[n.y * size.x + n.x]:
					ok = true
					break
		assert_true(ok, "âncora %s alcançável por flood fill a partir da base" % str(anchor["name"]))


func test_quadras_dentro_do_intervalo() -> void:
	_setup()
	var gen := _make_gen(SEED_A)
	var regions := gen.block_regions()
	assert_true(regions.size() >= 4, "pelo menos 4 quadras (veio %d)" % regions.size())
	for r in regions:
		assert_true(r.size.x >= _profile.block_min and r.size.x <= _profile.block_max,
			"quadra %s: largura %d fora de [%d, %d]" % [str(r), r.size.x, _profile.block_min, _profile.block_max])
		assert_true(r.size.y >= _profile.block_min and r.size.y <= _profile.block_max,
			"quadra %s: altura %d fora de [%d, %d]" % [str(r), r.size.y, _profile.block_min, _profile.block_max])


func test_becos_com_largura_1_ou_2() -> void:
	_setup()
	var gen := _make_gen(SEED_A)
	var size := gen.grid_size()
	var found := false
	for y in size.y:
		for x in size.x:
			if gen.cell(x, y).type != SkeletonCell.Type.ALLEY:
				continue
			found = true
			var width := mini(_run(gen, x, y, Vector2i(0, 1), size), _run(gen, x, y, Vector2i(1, 0), size))
			assert_true(width >= _profile.alley_min_width and width <= _profile.alley_max_width,
				"beco em (%d,%d) com largura %d fora de [%d, %d]"
					% [x, y, width, _profile.alley_min_width, _profile.alley_max_width])
	assert_true(found, "esqueleto deve ter ao menos um beco")


func test_pins_com_vizinhanca_proibida() -> void:
	_setup()
	var gen := _make_gen(SEED_A)
	var size := gen.grid_size()
	var pins := 0
	for y in size.y:
		for x in size.x:
			var c := gen.cell(x, y)
			if c.type != SkeletonCell.Type.PIN:
				continue
			pins += 1
			var touches_anchor := false
			for d in DIRS:
				var n := Vector2i(x + d.x, y + d.y)
				if n.x < 0 or n.y < 0 or n.x >= size.x or n.y >= size.y:
					continue
				var nc := gen.cell(n.x, n.y)
				if nc.type == SkeletonCell.Type.ANCHOR:
					touches_anchor = true
					assert_true(c.forbidden & _bit_for(d) != 0,
						"pino (%d,%d) sem bit %s na vizinhança proibida" % [x, y, str(d)])
			assert_true(touches_anchor, "pino (%d,%d) não toca nenhuma âncora" % [x, y])
	assert_true(pins >= 16, "pelo menos 16 pinos (anel das âncoras) — veio %d" % pins)


func _anchor_of_kind(gen: SkeletonGen, kind: StringName) -> Vector2i:
	for anchor in gen.anchors:
		if anchor["kind"] == kind:
			return anchor["cell"]
	return Vector2i.ZERO


func _walkable_ring_cell(gen: SkeletonGen, center: Vector2i) -> Vector2i:
	var size := gen.grid_size()
	for r in 4:
		for d in DIRS:
			var c := center + d * r
			if c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y:
				if gen.cell(c.x, c.y).is_walkable():
					return c
	return center


func _flood_fill(gen: SkeletonGen, start: Vector2i) -> PackedByteArray:
	var size := gen.grid_size()
	var visited := PackedByteArray()
	visited.resize(size.x * size.y)
	var stack: Array[Vector2i] = [start]
	visited[start.y * size.x + start.x] = 1
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		for d in DIRS:
			var n := c + d
			if n.x < 0 or n.y < 0 or n.x >= size.x or n.y >= size.y:
				continue
			var idx := n.y * size.x + n.x
			if visited[idx] or not gen.cell(n.x, n.y).is_walkable():
				continue
			visited[idx] = 1
			stack.append(n)
	return visited


func _run(gen: SkeletonGen, x: int, y: int, dir: Vector2i, size: Vector2i) -> int:
	var count := 0
	var c := Vector2i(x, y)
	while _is_alley(gen, c, size):
		count += 1
		c += dir
	c = Vector2i(x - dir.x, y - dir.y)
	while _is_alley(gen, c, size):
		count += 1
		c -= dir
	return count


func _is_alley(gen: SkeletonGen, c: Vector2i, size: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y:
		return false
	return gen.cell(c.x, c.y).type == SkeletonCell.Type.ALLEY


func _bit_for(d: Vector2i) -> int:
	if d == Vector2i(0, -1):
		return SkeletonCell.N_BIT
	if d == Vector2i(1, 0):
		return SkeletonCell.E_BIT
	if d == Vector2i(0, 1):
		return SkeletonCell.S_BIT
	return SkeletonCell.W_BIT
