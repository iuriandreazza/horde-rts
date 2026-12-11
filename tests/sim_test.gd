# tests/sim_test.gd
# Base para suites de teste headless. Cada método test_* recebe um
# contexto limpo; o runner limpa falhas entre métodos via reset().
class_name SimTest
extends RefCounted

var _failures: Array[String] = []
var _checks: int = 0


func check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)


func fail(message: String) -> void:
	check(false, message)


func assert_eq(actual: Variant, expected: Variant, message: String) -> void:
	check(actual == expected, "%s — esperado %s, veio %s" % [message, str(expected), str(actual)])


func assert_true(condition: bool, message: String) -> void:
	check(condition, message)


func failed() -> bool:
	return not _failures.is_empty()


func report() -> Array[String]:
	return _failures


func reset() -> void:
	_failures.clear()
	_checks = 0


func checks_count() -> int:
	return _checks
