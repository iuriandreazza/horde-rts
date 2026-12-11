# tools/ci/run_tests.gd
# Runner headless: descobre res://tests/test_*.gd e executa todos os
# métodos test_* de cada suite. Extends SceneTree para rodar com
# `godot --headless --script` sem depender da cena principal.
extends SceneTree

const TEST_DIR := "res://tests/"


func _initialize() -> void:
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
	var suite: RefCounted = script.new()
	var failures := 0
	for method: Dictionary in suite.get_method_list():
		var method_name: String = method["name"]
		if not method_name.begins_with("test_"):
			continue
		print("  %s" % method_name)
		suite.call(method_name)
		if suite.has_method("failed") and suite.failed():
			failures += 1
			for reason: String in suite.report():
				print("    FALHA: %s" % reason)
			suite.reset()
	if failures == 0:
		print("ok (%s)" % path.get_file())
	return failures
