# tests/test_skeleton_gen.gd
# M2-01a: determinismo, contagem de marcos, alcançabilidade, tamanho de
# quadras, largura de becos e pinos com vizinhança proibida — numa seed
# fixa e numa varredura de seeds.
#
# extends/preload por caminho de propósito: o runner roda em checkout limpo,
# sem o cache de classes globais do editor.
extends "res://tests/sim_test.gd"

const SkeletonGen := preload("res://src/sim/map/skeleton_gen.gd")
const SkeletonCell := preload("res://src/sim/map/skeleton_cell.gd")
const BlockProfile := preload("res://src/data/map/block_profile.gd")

const PROFILE_PATH := "res://src/data/map/block_profile.tres"
const SEED_A := 42
const SEED_B := 43
const SWEEP_FIRST := 1000
const SWEEP_COUNT := 50

var _profile: BlockProfile = load(PROFILE_PATH)


func _make_gen(seed_value: int) -> SkeletonGen:
	var gen := SkeletonGen.new()
	gen.profile = _profile
	gen.generate(seed_value)
	return gen


func test_determinismo_mesmo_seed() -> void:
	var a := _make_gen(SEED_A)
	var b := _make_gen(SEED_A)
	assert_eq(a.grid_size(), Vector2i(128, 128), "tamanho da grade")
	assert_eq(_fingerprint(a), _fingerprint(b), "mesmo seed: esqueleto idêntico célula por célula")
	assert_eq(a.anchors, b.anchors, "mesmo seed: lista de âncoras idêntica")


func test_seeds_diferentes_produzem_esqueletos_diferentes() -> void:
	check(_fingerprint(_make_gen(SEED_A)) != _fingerprint(_make_gen(SEED_B)),
		"seeds diferentes devem produzir esqueletos diferentes")


func test_contagem_de_ancoras() -> void:
	_check_anchor_counts(_make_gen(SEED_A), SEED_A)


func test_todas_ancoras_alcancaveis() -> void:
	_check_reachability(_make_gen(SEED_A), SEED_A)


func test_quadras_dentro_do_intervalo() -> void:
	_check_block_sizes(_make_gen(SEED_A), SEED_A)


func test_becos_com_largura_1_ou_2() -> void:
	var gen := _make_gen(SEED_A)
	_check_alley_widths(gen, SEED_A)
	check(_count_type(gen, SkeletonCell.Type.ALLEY) > 0, "seed %d: nenhum beco" % SEED_A)


func test_pins_com_vizinhanca_proibida() -> void:
	var gen := _make_gen(SEED_A)
	_check_pins(gen, SEED_A)
	var pins := _count_type(gen, SkeletonCell.Type.PIN)
	check(pins >= 16, "seed %d: pelo menos 16 pinos, veio %d" % [SEED_A, pins])


func test_varredura_de_seeds() -> void:
	var with_alleys := 0
	for seed_value in range(SWEEP_FIRST, SWEEP_FIRST + SWEEP_COUNT):
		var gen := _make_gen(seed_value)
		_check_anchor_counts(gen, seed_value)
		_check_reachability(gen, seed_value)
		_check_block_sizes(gen, seed_value)
		_check_alley_widths(gen, seed_value)
		_check_pins(gen, seed_value)
		if _count_type(gen, SkeletonCell.Type.ALLEY) > 0:
			with_alleys += 1
	check(with_alleys == SWEEP_COUNT, "becos presentes em %d/%d seeds" % [with_alleys, SWEEP_COUNT])


func _check_anchor_counts(gen: SkeletonGen, seed_value: int) -> void:
	var kinds := {}
	var cells := {}
	for anchor in gen.anchors:
		kinds[anchor["kind"]] = kinds.get(anchor["kind"], 0) + 1
		check(not cells.has(anchor["cell"]), "seed %d: âncoras sobrepostas em %s" % [seed_value, str(anchor["cell"])])
		cells[anchor["cell"]] = true
	var landmarks: int = kinds.get(&"landmark", 0)
	check(kinds.get(&"base", 0) == 1, "seed %d: base != 1" % seed_value)
	check(kinds.get(&"extraction", 0) == 1, "seed %d: extração != 1" % seed_value)
	check(landmarks >= _profile.landmark_min and landmarks <= _profile.landmark_max,
		"seed %d: %d marcos fora de [%d, %d]" % [seed_value, landmarks, _profile.landmark_min, _profile.landmark_max])
	check(kinds.get(&"scrap", 0) == _profile.scrap_zone_count, "seed %d: zonas de sucata" % seed_value)


# O centro da âncora é cercado pela própria footprint 3x3: o flood fill
# parte do anel de pinos (distância 2 do centro) da base.
func _check_reachability(gen: SkeletonGen, seed_value: int) -> void:
	var reachable := _flood_fill(gen, _anchor_center(gen, &"base") + Vector2i(0, -2))
	var size := gen.grid_size()
	for anchor in gen.anchors:
		var ok := false
		for d in SkeletonCell.DIRS:
			var n: Vector2i = anchor["cell"] + d * 2
			if _in(n, size) and reachable[n.y * size.x + n.x]:
				ok = true
		check(ok, "seed %d: âncora %s inalcançável a partir da base" % [seed_value, str(anchor["name"])])


func _check_block_sizes(gen: SkeletonGen, seed_value: int) -> void:
	var regions := gen.block_regions()
	check(regions.size() >= 2 + _profile.landmark_max + _profile.scrap_zone_count,
		"seed %d: só %d quadras" % [seed_value, regions.size()])
	for r in regions:
		var ok := r.size.x >= _profile.block_min and r.size.x <= _profile.block_max \
			and r.size.y >= _profile.block_min and r.size.y <= _profile.block_max
		check(ok, "seed %d: quadra %s fora de [%d, %d]" % [seed_value, str(r), _profile.block_min, _profile.block_max])


func _check_alley_widths(gen: SkeletonGen, seed_value: int) -> void:
	var size := gen.grid_size()
	for y in size.y:
		for x in size.x:
			if gen.cell(x, y).type != SkeletonCell.Type.ALLEY:
				continue
			var p := Vector2i(x, y)
			var width := mini(_alley_run(gen, p, Vector2i(0, 1)), _alley_run(gen, p, Vector2i(1, 0)))
			check(width >= _profile.alley_min_width and width <= _profile.alley_max_width,
				"seed %d: beco em %s com largura %d" % [seed_value, str(p), width])


func _check_pins(gen: SkeletonGen, seed_value: int) -> void:
	var size := gen.grid_size()
	for y in size.y:
		for x in size.x:
			var c := gen.cell(x, y)
			if c.type != SkeletonCell.Type.PIN:
				continue
			var touches_anchor := false
			for d in SkeletonCell.DIRS:
				var n := Vector2i(x, y) + d
				if _in(n, size) and gen.cell(n.x, n.y).type == SkeletonCell.Type.ANCHOR:
					touches_anchor = true
					check(c.forbidden & SkeletonCell.bit_for(d) != 0,
						"seed %d: pino (%d,%d) sem bit %s" % [seed_value, x, y, str(d)])
			check(touches_anchor, "seed %d: pino (%d,%d) não toca âncora" % [seed_value, x, y])


func _fingerprint(gen: SkeletonGen) -> PackedInt32Array:
	var out := PackedInt32Array()
	var size := gen.grid_size()
	for y in size.y:
		for x in size.x:
			var c := gen.cell(x, y)
			out.append(c.type * 16 + c.forbidden)
			out.append(hash(c.anchor_name))
	return out


func _anchor_center(gen: SkeletonGen, kind: StringName) -> Vector2i:
	for anchor in gen.anchors:
		if anchor["kind"] == kind:
			return anchor["cell"]
	fail("âncora %s ausente" % kind)
	return Vector2i.ZERO


func _flood_fill(gen: SkeletonGen, start: Vector2i) -> PackedByteArray:
	var size := gen.grid_size()
	var visited := PackedByteArray()
	visited.resize(size.x * size.y)
	var stack: Array[Vector2i] = [start]
	visited[start.y * size.x + start.x] = 1
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		for d in SkeletonCell.DIRS:
			var n := c + d
			if not _in(n, size) or visited[n.y * size.x + n.x] or not gen.cell(n.x, n.y).is_walkable():
				continue
			visited[n.y * size.x + n.x] = 1
			stack.append(n)
	return visited


func _alley_run(gen: SkeletonGen, p: Vector2i, dir: Vector2i) -> int:
	var count := 1
	for sign_value in [1, -1]:
		var c: Vector2i = p + dir * sign_value
		while _in(c, gen.grid_size()) and gen.cell(c.x, c.y).type == SkeletonCell.Type.ALLEY:
			count += 1
			c += dir * sign_value
	return count


func _count_type(gen: SkeletonGen, type: SkeletonCell.Type) -> int:
	var count := 0
	var size := gen.grid_size()
	for y in size.y:
		for x in size.x:
			if gen.cell(x, y).type == type:
				count += 1
	return count


func _in(p: Vector2i, size: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < size.x and p.y < size.y
