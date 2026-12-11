# src/sim/map/adjacency.gd
# Tabela de adjacência do WFC de sockets, montada uma vez no carregamento.
# Cada módulo vira até 4 variantes pré-assadas (rotação horária de 90°·r,
# N = -y). Rotações com sockets idênticos a uma anterior são descartadas,
# e o peso do módulo é dividido entre as variantes mantidas: weight é a
# massa total do módulo, não por rotação.
class_name Adjacency
extends RefCounted

const MapModule := preload("res://src/data/map/module.gd")
const S := MapModule.Socket

# Faces que podem se encostar, simétrico. OPEN = piso interno, YARD = chão
# externo, CLOSED = muro de terreno, SIDEWALK = borda fixa do esqueleto.
const _COMPATIBLE: Array[Array] = [
	[S.OPEN, S.OPEN],
	[S.YARD, S.YARD],
	[S.WALL, S.WALL],
	[S.CLOSED, S.CLOSED],
	[S.YARD, S.WALL], [S.YARD, S.WINDOW], [S.YARD, S.DOOR], [S.YARD, S.CLOSED],
	[S.SIDEWALK, S.YARD], [S.SIDEWALK, S.WALL], [S.SIDEWALK, S.WINDOW],
	[S.SIDEWALK, S.DOOR], [S.SIDEWALK, S.CLOSED],
	[S.CLOSED, S.WALL],
]

var modules: Array[MapModule] = []
var variant_module := PackedInt32Array()
var variant_rotation := PackedInt32Array()
var variant_weight := PackedFloat32Array()
# 4 sockets por variante, já rotacionados, ordem N, E, S, W.
var variant_sockets := PackedInt32Array()

var _socket_ok := PackedByteArray()
var _variant_ok := PackedByteArray()


func _init(source_modules: Array[MapModule]) -> void:
	modules = source_modules
	_build_socket_table()
	for m in modules.size():
		_add_variants(m)
	_build_variant_table()


# Em build exportado o 4.3 lista "x.tres.remap"; load("x.tres") resolve o
# remap. (ResourceLoader.list_directory só existe a partir do 4.4.)
static func load_dir(path: String) -> Array[MapModule]:
	var out: Array[MapModule] = []
	var files := Array(DirAccess.get_files_at(path))
	files.sort()
	for file_name: String in files:
		var resource_name := file_name.trim_suffix(".remap")
		if not resource_name.ends_with(".tres"):
			continue
		var module := load(path.path_join(resource_name)) as MapModule
		if module == null:
			push_error("Adjacency.load_dir: %s não é MapModule" % resource_name)
			continue
		out.append(module)
	if out.is_empty():
		push_error("Adjacency.load_dir: nenhum MapModule em %s" % path)
	return out


func variant_count() -> int:
	return variant_module.size()


func socket(variant: int, dir: int) -> int:
	return variant_sockets[variant * 4 + dir]


static func opposite(dir: int) -> int:
	return (dir + 2) % 4


static func sockets_fit(a: int, b: int) -> bool:
	for pair: Array in _COMPATIBLE:
		if (pair[0] == a and pair[1] == b) or (pair[0] == b and pair[1] == a):
			return true
	return false


# Variante b pode ficar no lado dir de a? O(1).
func fits(a: int, dir: int, b: int) -> bool:
	return _variant_ok[(a * variant_count() + b) * 4 + dir] == 1


# A face dir da variante encosta numa borda fixa com o socket dado? O(1).
func fits_socket(variant: int, dir: int, fixed_socket: int) -> bool:
	return _socket_ok[socket(variant, dir) * S.size() + fixed_socket] == 1


static func rotate(sockets: PackedInt32Array, r: int) -> PackedInt32Array:
	var out := PackedInt32Array([0, 0, 0, 0])
	for i in 4:
		out[(i + r) % 4] = sockets[i]
	return out


func _add_variants(m: int) -> void:
	var base := modules[m].sockets()
	var kept: Array[PackedInt32Array] = []
	var count := 4 if modules[m].rotations else 1
	for r in count:
		var rotated := rotate(base, r)
		if kept.has(rotated):
			continue
		kept.append(rotated)
		variant_module.append(m)
		variant_rotation.append(r)
		variant_sockets.append_array(rotated)
	for i in kept.size():
		variant_weight.append(modules[m].weight / kept.size())


func _build_socket_table() -> void:
	var n := S.size()
	_socket_ok.resize(n * n)
	for a in n:
		for b in n:
			_socket_ok[a * n + b] = 1 if sockets_fit(a, b) else 0


func _build_variant_table() -> void:
	var v := variant_count()
	_variant_ok.resize(v * v * 4)
	for a in v:
		for b in v:
			for dir in 4:
				var ok := sockets_fit(socket(a, dir), socket(b, opposite(dir)))
				_variant_ok[(a * v + b) * 4 + dir] = 1 if ok else 0
