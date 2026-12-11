# tests/test_adjacency.gd
# M2-01b (parte 1): módulos .tres e tabela de adjacência.
extends "res://tests/sim_test.gd"

const Adjacency := preload("res://src/sim/map/adjacency.gd")
const MapModule := preload("res://src/data/map/module.gd")

const MODULES_DIR := "res://src/data/map/modules"
const MIN_MODULES := 12

var _modules: Array[MapModule] = Adjacency.load_dir(MODULES_DIR)


# O gate de compilação só carrega .gd: .tres escrito à mão precisa deste teste.
func test_modulos_carregam_validos() -> bool:
	check(_modules.size() >= MIN_MODULES, "mínimo %d módulos, veio %d" % [MIN_MODULES, _modules.size()])
	var ids := {}
	for m in _modules:
		check(m != null, "módulo nulo em %s" % MODULES_DIR)
		if m == null:
			continue
		check(m.id != &"" and not ids.has(m.id), "id vazio ou repetido: %s" % m.id)
		ids[m.id] = true
		check(m.weight > 0.0, "%s: weight <= 0" % m.id)
	return true


func test_load_dir_descarta_recurso_que_nao_e_modulo() -> bool:
	var mixed := Adjacency.load_dir("res://tests/fixtures/modules_mixed")
	assert_eq(mixed.size(), 1, "só o MapModule válido entra")
	check(mixed.size() == 1 and mixed[0] != null and mixed[0].id == &"yard", "módulo válido preservado")
	return true


func test_quatro_rotacoes_voltam_a_identidade() -> bool:
	for m in _modules:
		var s := m.sockets()
		var r := s
		for i in 4:
			r = Adjacency.rotate(r, 1)
		assert_eq(r, s, "%s: 4 rotações" % m.id)
	var probe := PackedInt32Array([0, 1, 2, 3])
	assert_eq(Adjacency.rotate(probe, 1), PackedInt32Array([3, 0, 1, 2]), "rotação horária: W vai para N")
	return true


func test_rotacoes_identicas_descartadas_e_peso_preservado() -> bool:
	var adj := Adjacency.new(_modules)
	var mass := {}
	var seen := {}
	for v in adj.variant_count():
		var key := "%d:%s" % [adj.variant_module[v], str(_sockets_of(adj, v))]
		check(not seen.has(key), "variante duplicada: %s" % key)
		seen[key] = true
		mass[adj.variant_module[v]] = mass.get(adj.variant_module[v], 0.0) + adj.variant_weight[v]
	for m in _modules.size():
		check(is_equal_approx(mass[m], _modules[m].weight), "%s: massa de peso %f" % [_modules[m].id, mass[m]])
	return true


func test_tabela_simetrica() -> bool:
	var adj := Adjacency.new(_modules)
	for a in adj.variant_count():
		for b in adj.variant_count():
			for dir in 4:
				check(adj.fits(a, dir, b) == adj.fits(b, Adjacency.opposite(dir), a),
					"assimetria entre %d e %d na direção %d" % [a, b, dir])
	return true


func test_todo_modulo_tem_vizinho_em_cada_direcao() -> bool:
	var adj := Adjacency.new(_modules)
	for a in adj.variant_count():
		for dir in 4:
			var any := false
			for b in adj.variant_count():
				any = any or adj.fits(a, dir, b)
			check(any, "variante %d sem vizinho na direção %d" % [a, dir])
	return true


func test_regras_de_socket() -> bool:
	var S := MapModule.Socket
	check(Adjacency.sockets_fit(S.OPEN, S.OPEN), "piso com piso")
	check(not Adjacency.sockets_fit(S.OPEN, S.YARD), "piso interno não encosta em pátio sem parede")
	check(Adjacency.sockets_fit(S.DOOR, S.SIDEWALK), "porta dá para calçada")
	check(not Adjacency.sockets_fit(S.DOOR, S.WALL), "porta não dá para parede")
	check(not Adjacency.sockets_fit(S.WINDOW, S.CLOSED), "janela não dá para muro ou borda do mapa")
	var adj := Adjacency.new(_modules)
	var room := _variant_of(adj, &"room")
	check(not adj.fits_socket(room, 0, S.SIDEWALK), "sala aberta não encosta na calçada")
	return true


func _variant_of(adj: Adjacency, module_id: StringName) -> int:
	for v in adj.variant_count():
		if _modules[adj.variant_module[v]].id == module_id:
			return v
	fail("módulo %s ausente" % module_id)
	return 0


func _sockets_of(adj: Adjacency, v: int) -> PackedInt32Array:
	return adj.variant_sockets.slice(v * 4, v * 4 + 4)
