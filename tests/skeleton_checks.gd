# tests/skeleton_checks.gd
# Verificadores de invariantes do esqueleto, compartilhados entre os
# testes de seed fixa e a varredura. Não é suite (não começa com test_).
extends "res://tests/sim_test.gd"

const SkeletonGen := preload("res://src/sim/map/skeleton_gen.gd")
const SkeletonCell := preload("res://src/sim/map/skeleton_cell.gd")
const BlockProfile := preload("res://src/data/map/block_profile.gd")

const PROFILE_PATH := "res://src/data/map/block_profile.tres"

var _profile: BlockProfile = load(PROFILE_PATH)


func _make_gen(seed_value: int) -> SkeletonGen:
	var gen := SkeletonGen.new()
	gen.profile = _profile
	check(gen.generate(seed_value), "seed %d: generate() falhou" % seed_value)
	return gen


# Pátio PIN fechado (8-vizinhança), nenhum beco dentro da quadra da âncora
# e extração na quadra mais distante da base entre as âncoras.
func _check_anchor_blocks(gen: SkeletonGen, seed_value: int) -> void:
	var base := _anchor_center(gen, &"base")
	var extraction := _anchor_center(gen, &"extraction")
	for anchor in gen.anchors:
		var center: Vector2i = anchor["cell"]
		check(Vector2(center).distance_to(base) <= Vector2(extraction).distance_to(base),
			"seed %d: %s mais longe da base que a extração" % [seed_value, str(anchor["name"])])
		var footprint := _anchor_footprint(center)
		for y in range(footprint.position.y - 1, footprint.end.y + 1):
			for x in range(footprint.position.x - 1, footprint.end.x + 1):
				var inside := footprint.has_point(Vector2i(x, y))
				var t := gen.cell(x, y).type
				check(inside or t == SkeletonCell.Type.PIN,
					"seed %d: pátio de %s aberto em (%d,%d)" % [seed_value, str(anchor["name"]), x, y])
		for r in gen.block_regions():
			if r.has_point(center):
				check(not _has_type_in(gen, r, SkeletonCell.Type.ALLEY),
					"seed %d: beco dentro da quadra de %s" % [seed_value, str(anchor["name"])])


func _has_type_in(gen: SkeletonGen, r: Rect2i, type: SkeletonCell.Type) -> bool:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if gen.cell(x, y).type == type:
				return true
	return false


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


# Só solo fixo conta (rua, calçada, beco, pino): BLOCK será preenchido
# pelo WFC e pode virar parede. O flood fill parte do pátio da base.
func _check_reachability(gen: SkeletonGen, seed_value: int) -> void:
	var reachable := _flood_fill(gen, _ring_cell(_anchor_center(gen, &"base"), Vector2i(0, -1)))
	var size := gen.grid_size()
	for anchor in gen.anchors:
		var ok := false
		for d in SkeletonCell.DIRS:
			var n := _ring_cell(anchor["cell"], d)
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
			# Calçada só pode tocar o beco pela ponta (eixo em que ele corre),
			# nunca pela lateral.
			for d in SkeletonCell.DIRS:
				var n := p + d
				if _in(n, size) and gen.cell(n.x, n.y).type == SkeletonCell.Type.SIDEWALK:
					check(_alley_run(gen, p, d) > _profile.alley_max_width,
						"seed %d: beco em %s colado na calçada pela lateral" % [seed_value, str(p)])


# Pino = pátio ou acesso de uma âncora: fica dentro da quadra dela e
# declara exatamente os vizinhos intocáveis (âncora, fora do mapa).
func _check_pins(gen: SkeletonGen, seed_value: int) -> void:
	var size := gen.grid_size()
	var anchor_blocks: Array[Rect2i] = []
	for r in gen.block_regions():
		for anchor in gen.anchors:
			if r.has_point(anchor["cell"]):
				anchor_blocks.append(r)
	for y in size.y:
		for x in size.x:
			var c := gen.cell(x, y)
			if c.type != SkeletonCell.Type.PIN:
				continue
			var expected := 0
			for d in SkeletonCell.DIRS:
				var n := Vector2i(x, y) + d
				if not _in(n, size) or gen.cell(n.x, n.y).type == SkeletonCell.Type.ANCHOR:
					expected |= SkeletonCell.bit_for(d)
			check(c.forbidden == expected,
				"seed %d: pino (%d,%d) máscara %d, esperado %d" % [seed_value, x, y, c.forbidden, expected])
			var owned := false
			for r in anchor_blocks:
				owned = owned or r.has_point(Vector2i(x, y))
			check(owned, "seed %d: pino (%d,%d) fora de quadra de âncora" % [seed_value, x, y])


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
			if not _in(n, size) or visited[n.y * size.x + n.x] or not _is_fixed_ground(gen.cell(n.x, n.y)):
				continue
			visited[n.y * size.x + n.x] = 1
			stack.append(n)
	return visited


func _is_fixed_ground(c: SkeletonCell) -> bool:
	return c.type != SkeletonCell.Type.BLOCK and c.is_walkable()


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


# Mesma conta de SkeletonAnchors: centro = posição + tamanho / 2.
func _anchor_footprint(center: Vector2i) -> Rect2i:
	var size := Vector2i(_profile.anchor_size, _profile.anchor_size)
	return Rect2i(center - size / 2, size)


# Célula do pátio PIN no meio do lado dir (unitário) da âncora.
func _ring_cell(center: Vector2i, dir: Vector2i) -> Vector2i:
	var f := _anchor_footprint(center)
	match dir:
		Vector2i(0, -1):
			return Vector2i(center.x, f.position.y - 1)
		Vector2i(0, 1):
			return Vector2i(center.x, f.end.y)
		Vector2i(-1, 0):
			return Vector2i(f.position.x - 1, center.y)
	return Vector2i(f.end.x, center.y)
