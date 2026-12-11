# tests/test_skeleton_gen.gd
# M2-01a: determinismo, contagem de marcos, alcançabilidade, tamanho de
# quadras, largura de becos e pinos com vizinhança proibida — numa seed
# fixa e numa varredura de seeds.
#
# extends/preload por caminho de propósito: o runner roda em checkout limpo,
# sem o cache de classes globais do editor.
extends "res://tests/skeleton_checks.gd"

const SEED_A := 42
const SEED_B := 43
const SWEEP_FIRST := 1000
const SWEEP_COUNT := 50


func test_determinismo_mesmo_seed() -> bool:
	var a := _make_gen(SEED_A)
	var b := _make_gen(SEED_A)
	assert_eq(a.grid_size(), Vector2i(128, 128), "tamanho da grade")
	assert_eq(_fingerprint(a), _fingerprint(b), "mesmo seed: esqueleto idêntico célula por célula")
	assert_eq(a.anchors, b.anchors, "mesmo seed: lista de âncoras idêntica")
	return true


func test_seeds_diferentes_produzem_esqueletos_diferentes() -> bool:
	check(_fingerprint(_make_gen(SEED_A)) != _fingerprint(_make_gen(SEED_B)),
		"seeds diferentes devem produzir esqueletos diferentes")
	return true


func test_contagem_de_ancoras() -> bool:
	_check_anchor_counts(_make_gen(SEED_A), SEED_A)
	return true


func test_todas_ancoras_alcancaveis() -> bool:
	_check_reachability(_make_gen(SEED_A), SEED_A)
	return true


func test_quadras_dentro_do_intervalo() -> bool:
	_check_block_sizes(_make_gen(SEED_A), SEED_A)
	return true


func test_becos_com_largura_1_ou_2() -> bool:
	var gen := _make_gen(SEED_A)
	_check_alley_widths(gen, SEED_A)
	check(_count_type(gen, SkeletonCell.Type.ALLEY) > 0, "seed %d: nenhum beco" % SEED_A)
	return true


func test_pins_com_vizinhanca_proibida() -> bool:
	var gen := _make_gen(SEED_A)
	_check_pins(gen, SEED_A)
	var pins := _count_type(gen, SkeletonCell.Type.PIN)
	check(pins >= 16, "seed %d: pelo menos 16 pinos, veio %d" % [SEED_A, pins])
	return true


func test_varredura_de_seeds() -> bool:
	var with_alleys := 0
	for seed_value in range(SWEEP_FIRST, SWEEP_FIRST + SWEEP_COUNT):
		var gen := _make_gen(seed_value)
		_check_anchor_counts(gen, seed_value)
		_check_reachability(gen, seed_value)
		_check_block_sizes(gen, seed_value)
		_check_alley_widths(gen, seed_value)
		_check_pins(gen, seed_value)
		_check_anchor_blocks(gen, seed_value)
		if _count_type(gen, SkeletonCell.Type.ALLEY) > 0:
			with_alleys += 1
	check(with_alleys == SWEEP_COUNT, "becos presentes em %d/%d seeds" % [with_alleys, SWEEP_COUNT])
	return true


# Mapa estreito: toda quadra encosta nas duas bordas do eixo x, então beco
# horizontal não teria calçada em nenhuma ponta. Todo beco precisa ter
# ao menos uma ponta na calçada.
func test_beco_sempre_tem_ponta_na_calcada() -> bool:
	var narrow: BlockProfile = _profile.duplicate()
	narrow.map_width = 20
	narrow.map_height = 400
	narrow.alley_chance = 1.0
	narrow.alley_horizontal_chance = 1.0
	var gen := SkeletonGen.new()
	gen.profile = narrow
	check(gen.generate(SEED_A), "mapa estreito deve gerar")
	var size := gen.grid_size()
	for y in size.y:
		for x in size.x:
			check(gen.cell(x, y).type != SkeletonCell.Type.ALLEY,
				"beco horizontal sem calçada em (%d,%d)" % [x, y])
	return true


func test_perfil_invalido_falha_explicitamente() -> bool:
	var bad: BlockProfile = _profile.duplicate()
	bad.landmark_names = [&"mercado", &"escola"]
	var gen := SkeletonGen.new()
	gen.profile = bad
	check(not gen.generate(SEED_A), "perfil com menos nomes que landmark_min deve falhar")
	check(gen.anchors.is_empty(), "falha não deixa âncoras parciais")
	bad = _profile.duplicate()
	bad.block_max = 12
	gen.profile = bad
	check(not gen.generate(SEED_A), "perfil não particionável deve falhar")
	bad = _profile.duplicate()
	bad.alley_max_width = 7
	gen.profile = bad
	check(not gen.generate(SEED_A), "beco que não cabe na quadra deve falhar")
	bad = _profile.duplicate()
	bad.sidewalk_width = 0
	gen.profile = bad
	check(not gen.generate(SEED_A), "sem calçada a quadra encostaria na rua")
	bad = _profile.duplicate()
	bad.anchor_size = 0
	gen.profile = bad
	check(not gen.generate(SEED_A), "anchor_size 0 deve falhar")
	bad = _profile.duplicate()
	bad.landmark_max = 8
	gen.profile = bad
	check(gen.generate(SEED_A), "landmark_max acima dos nomes usa o limite efetivo")
	return true
