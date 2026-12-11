# tests/test_wfc_solver.gd
# M2-01b (parte 2): solver WFC de sockets por quadra.
extends "res://tests/sim_test.gd"

const Adjacency := preload("res://src/sim/map/adjacency.gd")
const WfcDomain := preload("res://src/sim/map/wfc_domain.gd")
const WfcSolver := preload("res://src/sim/map/wfc_solver.gd")
const SkeletonGen := preload("res://src/sim/map/skeleton_gen.gd")
const SkeletonGrid := preload("res://src/sim/map/skeleton_grid.gd")
const SkeletonCell := preload("res://src/sim/map/skeleton_cell.gd")
const MapModule := preload("res://src/data/map/module.gd")

const PIN_SEEDS := 100
const ISOLATED := Rect2i(1, 1, 12, 12)
const TRAP_REGION := Rect2i(1, 1, 2, 2)

var _adj: Adjacency = Adjacency.new(Adjacency.load_dir("res://src/data/map/modules"))
var _profile: Resource = load("res://src/data/map/block_profile.tres")


func test_quadra_isolada_resolve_com_sockets_validos() -> bool:
	var grid := _isolated_grid()
	var result := WfcSolver.new(_adj).solve_block(grid, ISOLATED, 7)
	check(result.ok, "quadra 12x12 deve resolver")
	_check_solution(grid, result, "isolada")
	return true


func test_determinismo_mesma_seed() -> bool:
	var grid := _isolated_grid()
	var a := WfcSolver.new(_adj).solve_block(grid, ISOLATED, 11)
	var b := WfcSolver.new(_adj).solve_block(grid, ISOLATED, 11)
	var c := WfcSolver.new(_adj).solve_block(grid, ISOLATED, 12)
	assert_eq(a.variants, b.variants, "mesma seed, mesmo resultado")
	check(a.variants != c.variants, "seeds diferentes devem divergir")
	return true


# Desempate pelo primeiro índice faria a geração começar sempre na mesma
# célula e crescer em diagonal. Na quadra isolada, os 4 cantos empatam como
# menor entropia: o sorteio tem de passar por todos eles.
func test_desempate_sorteado_pelo_rng() -> bool:
	var grid := _isolated_grid()
	var firsts := {}
	for s in 20:
		firsts[WfcSolver.new(_adj).solve_block(grid, ISOLATED, s).first_cell] = true
	var w := ISOLATED.size.x
	var corners := [0, w - 1, w * (w - 1), w * w - 1]
	for corner in corners:
		check(firsts.has(corner), "canto %d nunca foi o primeiro sorteado" % corner)
	assert_eq(firsts.size(), corners.size(), "primeira célula só entre os cantos empatados")
	return true


func test_quadra_impossivel_falha_explicitamente() -> bool:
	var grid := _isolated_grid()
	for i in 14:
		grid.cell(i, 0).type = SkeletonCell.Type.STREET
	var solver := WfcSolver.new(_adj)
	solver.max_attempts = 3
	var result := solver.solve_block(grid, ISOLATED, 1)
	check(not result.ok, "rua encostada na quadra não tem módulo compatível")
	assert_eq(result.attempts, 3, "esgota as tentativas com seed+1")
	check(result.variants.is_empty(), "falha não devolve resultado parcial")
	return true


# Instância 2x2 achada por busca exaustiva: o módulo "armadilha" passa pela
# propagação inicial, mas escolhê-lo em qualquer célula esvazia um vizinho.
# Com peso alto ele é escolhido, e o solver precisa voltar atrás.
func test_backtracking_desfaz_escolha_ruim() -> bool:
	var trap_adj := _trap_adjacency()
	var grid := _trap_grid()
	var saw_backtrack := false
	for s in 10:
		var result := WfcSolver.new(trap_adj).solve_block(grid, TRAP_REGION, s)
		check(result.ok, "seed %d: instância armadilha é solúvel" % s)
		# Desfazer proíbe a variante escolhida: a armadilha cai de vez em 1 ou
		# 2 voltas, na primeira tentativa. Sem isso o solver a re-sortearia.
		check(result.attempts == 1 and result.backtracks <= 2,
			"seed %d: %d backtracks em %d tentativas" % [s, result.backtracks, result.attempts])
		saw_backtrack = saw_backtrack or result.backtracks > 0
		for v in result.variants:
			check(trap_adj.variant_module[v] != TRAP_MODULE, "seed %d: armadilha ficou na solução" % s)
	check(saw_backtrack, "nenhuma seed exercitou o backtracking")
	return true


func test_orcamento_de_backtracking_aborta_a_quadra() -> bool:
	var solver := WfcSolver.new(_trap_adjacency())
	solver.max_backtracks = 0
	solver.max_attempts = 2
	var failures := 0
	for s in 10:
		var result := solver.solve_block(_trap_grid(), TRAP_REGION, s * 2)
		if not result.ok:
			failures += 1
			check(result.variants.is_empty(), "falha não devolve resultado parcial")
			assert_eq(result.attempts, 2, "esgota as tentativas")
	check(failures > 0, "orçamento 0 deveria abortar ao menos uma quadra")
	return true


# 64 variantes não cabem na máscara de 64 bits (um bit fica de folga para
# o sinal): o solver recusa a quadra em vez de calcular lixo.
func test_variantes_demais_recusa_explicitamente() -> bool:
	var mods: Array[MapModule] = []
	for i in 16:
		var m := MapModule.new()
		m.id = StringName("wide_%d" % i)
		m.north = (i % 2) * 4
		m.east = 1 + (i / 2) % 2 * 4
		m.south = 2 + (i / 4) % 2 * 4
		m.west = 3 + (i / 8) % 2 * 4
		mods.append(m)
	var adj := Adjacency.new(mods)
	assert_eq(adj.variant_count(), 64, "16 módulos x 4 rotações distintas")
	var result := WfcSolver.new(adj).solve_block(_isolated_grid(), ISOLATED, 1)
	check(not result.ok and result.variants.is_empty(), "64 variantes deve recusar")
	check(WfcDomain.MAX_VARIANTS - _adj.variant_count() >= 0, "módulos do jogo cabem no limite")
	return true


# Pinos (e todo o esqueleto) intactos: o solver só devolve variantes para
# células BLOCK da quadra e nunca escreve na grade.
func test_pinos_intactos_em_100_seeds() -> bool:
	var solver := WfcSolver.new(_adj)
	for s in PIN_SEEDS:
		var gen := SkeletonGen.new()
		gen.profile = _profile
		gen.generate(s)
		var before := _fingerprint(gen.grid())
		for region in _anchor_regions(gen):
			var result := solver.solve_block(gen.grid(), region, s)
			check(result.ok, "seed %d: quadra %s sem solução" % [s, str(region)])
			_check_fixed_untouched(gen.grid(), result, s)
		assert_eq(_fingerprint(gen.grid()), before, "seed %d: esqueleto alterado" % s)
	return true


func test_mapa_inteiro_respeita_adjacencia() -> bool:
	var gen := SkeletonGen.new()
	gen.profile = _profile
	gen.generate(42)
	var solver := WfcSolver.new(_adj)
	for region in gen.block_regions():
		var result := solver.solve_block(gen.grid(), region, 42)
		check(result.ok, "seed 42: quadra %s sem solução" % str(region))
		_check_solution(gen.grid(), result, "seed 42 %s" % str(region))
	return true


func _check_solution(grid: SkeletonGrid, result: WfcSolver.Result, label: String) -> void:
	var r := result.region
	for i in result.variants.size():
		var v := result.variants[i]
		if v == WfcSolver.FIXED:
			continue
		var p := r.position + Vector2i(i % r.size.x, i / r.size.x)
		for dir in 4:
			var n := p + SkeletonCell.DIRS[dir]
			if r.has_point(n) and grid.cell(n.x, n.y).type == SkeletonCell.Type.BLOCK:
				var w := result.variants[(n.y - r.position.y) * r.size.x + n.x - r.position.x]
				check(_adj.fits(v, dir, w), "%s: %s e %s incompatíveis" % [label, str(p), str(n)])
			else:
				check(_adj.fits_socket(v, dir, WfcDomain.fixed_socket(grid, n)),
					"%s: %s não encaixa na borda fixa %s" % [label, str(p), str(n)])


func _check_fixed_untouched(grid: SkeletonGrid, result: WfcSolver.Result, s: int) -> void:
	var r := result.region
	check(result.variants.size() == r.get_area(), "seed %d: resultado fora do tamanho da quadra" % s)
	for i in result.variants.size():
		var p := r.position + Vector2i(i % r.size.x, i / r.size.x)
		var is_block := grid.cell(p.x, p.y).type == SkeletonCell.Type.BLOCK
		check(is_block == (result.variants[i] != WfcSolver.FIXED),
			"seed %d: célula %s fixa recebeu variante (ou livre ficou sem)" % [s, str(p)])


func _anchor_regions(gen: SkeletonGen) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for region in gen.block_regions():
		for anchor in gen.anchors:
			if region.has_point(anchor["cell"]):
				out.append(region)
	return out


# Sockets N, E, S, W (MapModule.Socket): SIDEWALK=1, YARD=3, DOOR=4,
# WINDOW=5, CLOSED=7. O índice 2 é a armadilha. Bordas: N e S beco
# (socket YARD), E e W calçada. As 4 células empatam com 3 opções.
const TRAP_MODULE := 2


func _trap_adjacency() -> Adjacency:
	var specs := [[3, 4, 1, 7, 1.0], [7, 3, 5, 3, 1.0], [4, 5, 5, 4, 1000.0]]
	var mods: Array[MapModule] = []
	for i in specs.size():
		var m := MapModule.new()
		m.id = StringName("trap_%d" % i)
		m.north = specs[i][0]
		m.east = specs[i][1]
		m.south = specs[i][2]
		m.west = specs[i][3]
		m.weight = specs[i][4]
		m.rotations = false
		mods.append(m)
	return Adjacency.new(mods)


func _trap_grid() -> SkeletonGrid:
	var grid := SkeletonGrid.new(4, 4)
	for i in [1, 2]:
		grid.cell(i, 0).type = SkeletonCell.Type.ALLEY
		grid.cell(i, 3).type = SkeletonCell.Type.ALLEY
		grid.cell(0, i).type = SkeletonCell.Type.SIDEWALK
		grid.cell(3, i).type = SkeletonCell.Type.SIDEWALK
	return grid


func _isolated_grid() -> SkeletonGrid:
	var grid := SkeletonGrid.new(14, 14)
	for y in 14:
		for x in 14:
			if not ISOLATED.has_point(Vector2i(x, y)):
				grid.cell(x, y).type = SkeletonCell.Type.SIDEWALK
	return grid


func _fingerprint(grid: SkeletonGrid) -> PackedInt32Array:
	var out := PackedInt32Array()
	for y in grid.height:
		for x in grid.width:
			var c := grid.cell(x, y)
			out.append(c.type * 16 + c.forbidden)
	return out
