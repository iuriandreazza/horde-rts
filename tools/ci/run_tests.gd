# tools/ci/run_tests.gd
# Runner headless: descobre res://tests/test_*.gd e executa todos os
# métodos test_* de cada suite. Extends SceneTree para rodar com
# `godot --headless --script` sem depender da cena principal.
#
# As suites e o src/ usam extends/preload por caminho (não classe global),
# então o runner não depende do cache de classes globais do editor: num
# checkout limpo, os dois comandos de aceite funcionam sozinhos.
extends SceneTree

const TEST_DIR := "res://tests/"
const SCAN_DIRS: Array[String] = ["res://src/", "res://tests/"]


func _initialize() -> void:
	if not _compile_gate():
		print("FALHOU: compilação de scripts do projeto")
		quit(1)
		return
	var dir := DirAccess.open(TEST_DIR)
	if dir == null:
		print("ERRO: diretório de testes não encontrado: ", TEST_DIR)
		quit(1)
		return
	var suites := 0
	var total_failures := 0
	for file_name: String in dir.get_files():
		if not (file_name.begins_with("test_") and file_name.ends_with(".gd")):
			continue
		suites += 1
		total_failures += _run_suite(TEST_DIR + file_name)
	if total_failures > 0:
		print("FALHOU: %d falha(s) em %d suite(s)" % [total_failures, suites])
		quit(1)
	else:
		print("PASSOU: %d suite(s), 0 falha(s)" % suites)
		quit(0)


func _run_suite(path: String) -> int:
	var script: GDScript = load(path)
	if script == null or not script.can_instantiate():
		print("  ERRO: não foi possível carregar %s" % path)
		return 1
	if _init_requires_args(script):
		print("  ERRO: %s tem _init com argumentos obrigatórios" % path)
		return 1
	var suite: RefCounted = script.new()
	if suite == null:
		print("  ERRO: %s não instanciou (construtor com argumento ou erro em _init)" % path)
		return 1
	if not suite.has_method("failed"):
		print("  ERRO: %s não estende tests/sim_test.gd" % path)
		return 1
	var failures := 0
	for method: Dictionary in suite.get_method_list():
		var method_name: String = method["name"]
		if not method_name.begins_with("test_"):
			continue
		print("  %s" % method_name)
		# Teste é `-> bool` e termina em `return true`. Erro de runtime aborta
		# o método e call() devolve o default (false): não passa calado.
		var completed: bool = suite.call(method_name) == true
		if not completed:
			print("    FALHA: %s abortou (erro de runtime) ou não retornou true" % method_name)
		if not completed or suite.failed():
			failures += 1
			for reason: String in suite.report():
				print("    FALHA: %s" % reason)
			suite.reset()
	if failures == 0:
		print("ok (%s)" % path.get_file())
	return failures


# No 4.3, new() com _init de argumentos obrigatórios só loga o erro e
# devolve uma instância mesmo assim: a suite rodaria e "passaria".
func _init_requires_args(script: GDScript) -> bool:
	for method: Dictionary in script.get_script_method_list():
		if method["name"] == "_init":
			var args: Array = method["args"]
			var defaults: Array = method["default_args"]
			return args.size() > defaults.size()
	return false


func _compile_gate() -> bool:
	# Carrega todo script do projeto antes dos testes: uma dependência
	# quebrada não pode deixar a suite "passar" com instância nil.
	var ok := true
	for base: String in SCAN_DIRS:
		if not _check_scripts(base):
			ok = false
	return ok


func _check_scripts(path: String) -> bool:
	var ok := true
	var dir := DirAccess.open(path)
	if dir == null:
		return true
	for file_name: String in dir.get_files():
		if not file_name.ends_with(".gd"):
			continue
		var script: GDScript = load(path + file_name)
		if script == null or not script.can_instantiate():
			print("  ERRO: compilação falhou em %s" % (path + file_name))
			ok = false
	for dir_name: String in dir.get_directories():
		if not _check_scripts(path + dir_name + "/"):
			ok = false
	return ok
