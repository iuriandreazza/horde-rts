# tests/test_cordons.gd
# M2-01b3: cordões de escombro criam gargalos reais entre base e extração.
extends "res://tests/skeleton_checks.gd"

const SEED_FIRST := 3000
const SEED_COUNT := 40
# 1 a 2 seeds em 200 ficam sem corredor elegível (medido em 1..200,
# 1000..1199 e 3000..3199); o validador refaz.
const MIN_WITH_CORDON := 38


func test_perfil_sem_cordao_e_recusado() -> bool:
	var p: BlockProfile = _profile.duplicate()
	p.cordon_count = 0
	check(not p.validation_errors().is_empty(), "cordon_count 0 deveria ser recusado")
	return true


func test_cordoes_paralelos_e_dentro_do_limite() -> bool:
	var with_cordon := 0
	for s in range(SEED_FIRST, SEED_FIRST + SEED_COUNT):
		var gen := _make_gen(s)
		# Só solo fixo (sem miolo de quadra): a rota não pode depender do WFC.
		_check_reachability(gen, s)
		check(gen.cordons.size() <= _profile.cordon_count, "seed %d: cordões demais" % s)
		if gen.cordons.is_empty():
			continue
		with_cordon += 1
		for c in gen.cordons:
			check(c["vertical"] == gen.cordons[0]["vertical"], "seed %d: cordões cruzados" % s)
			_check_band(gen, c, s)
	check(with_cordon >= MIN_WITH_CORDON, "só %d de %d seeds com cordão" % [with_cordon, SEED_COUNT])
	return true


# Toda célula da passagem é articulação: sem ela, nem atravessando quadras
# (pior caso, quadra toda caminhável) a extração é alcançável.
func test_passagem_e_o_unico_caminho() -> bool:
	for s in range(SEED_FIRST, SEED_FIRST + SEED_COUNT):
		var gen := _make_gen(s)
		var base := _ring_cell(_anchor_center(gen, &"base"), Vector2i(0, -1))
		var target := _ring_cell(_anchor_center(gen, &"extraction"), Vector2i(0, -1))
		check(_reaches(gen, base, target, Vector2i(-1, -1)), "seed %d: extração inalcançável" % s)
		for c in gen.cordons:
			for cell in _gap_cells(c):
				check(not _reaches(gen, base, target, cell), "seed %d: cordão contornável sem %s" % [s, str(cell)])
	return true


func test_beco_sem_saida_respeita_limite() -> bool:
	for s in range(SEED_FIRST, SEED_FIRST + SEED_COUNT):
		var gen := _make_gen(s)
		for r in _alley_rects(gen):
			var horizontal := r.size.x >= r.size.y
			var dirs: Array[int] = [3, 1]
			if not horizontal:
				dirs = [0, 2]
			var open := 0
			for dir in dirs:
				if gen.grid().outside_type(r, dir) == SkeletonCell.Type.SIDEWALK:
					open += 1
			var length := r.size.x if horizontal else r.size.y
			check(open >= 1, "seed %d: beco %s sem ponta na calçada" % [s, str(r)])
			check(open == 2 or length <= _profile.alley_dead_end_max,
				"seed %d: beco sem saída %s com %d células" % [s, str(r), length])
	return true


func _check_band(gen: SkeletonGen, c: Dictionary, s: int) -> void:
	var gaps := _gap_cells(c)
	var size := gen.grid_size()
	var span := size.y if c["vertical"] else size.x
	for t in span:
		for offset in _profile.corridor_width():
			var p := Vector2i(c["start"] + offset, t) if c["vertical"] else Vector2i(t, c["start"] + offset)
			var expected := SkeletonCell.Type.STREET if gaps.has(p) else SkeletonCell.Type.RUBBLE
			check(gen.cell(p.x, p.y).type == expected, "seed %d: faixa do cordão errada em %s" % [s, str(p)])
		# Acesso de âncora termina na calçada: encostado no cordão, ficaria sem saída.
		for offset in [-1, _profile.corridor_width()]:
			var q := Vector2i(c["start"] + offset, t) if c["vertical"] else Vector2i(t, c["start"] + offset)
			check(not _in(q, size) or gen.cell(q.x, q.y).type != SkeletonCell.Type.PIN,
				"seed %d: acesso de âncora encostado no cordão em %s" % [s, str(q)])


func _gap_cells(c: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var step := Vector2i(1, 0) if c["vertical"] else Vector2i(0, 1)
	for i in _profile.corridor_width():
		out.append(c["gap"] + step * i)
	return out


func _reaches(gen: SkeletonGen, from: Vector2i, to: Vector2i, banned: Vector2i) -> bool:
	var size := gen.grid_size()
	var seen := PackedByteArray()
	seen.resize(size.x * size.y)
	var stack: Array[Vector2i] = [from]
	seen[from.y * size.x + from.x] = 1
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		if c == to:
			return true
		for d in SkeletonCell.DIRS:
			var n := c + d
			if not _in(n, size) or n == banned or seen[n.y * size.x + n.x]:
				continue
			if gen.cell(n.x, n.y).is_walkable():
				seen[n.y * size.x + n.x] = 1
				stack.append(n)
	return false


func _alley_rects(gen: SkeletonGen) -> Array[Rect2i]:
	var size := gen.grid_size()
	var seen := PackedByteArray()
	seen.resize(size.x * size.y)
	var out: Array[Rect2i] = []
	for i in seen.size():
		var p := Vector2i(i % size.x, i / size.x)
		if seen[i] or gen.cell(p.x, p.y).type != SkeletonCell.Type.ALLEY:
			continue
		var rect := Rect2i(p, Vector2i.ONE)
		var stack: Array[Vector2i] = [p]
		seen[i] = 1
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			rect = rect.merge(Rect2i(c, Vector2i.ONE))
			for d in SkeletonCell.DIRS:
				var n := c + d
				if _in(n, size) and not seen[n.y * size.x + n.x] and gen.cell(n.x, n.y).type == SkeletonCell.Type.ALLEY:
					seen[n.y * size.x + n.x] = 1
					stack.append(n)
		out.append(rect)
	return out
