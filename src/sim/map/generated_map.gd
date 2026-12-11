# src/sim/map/generated_map.gd
# Mapa gerado e validado (contrato do prompt de geração, seção 4). Todas as
# camadas são por célula, índice y * width + x.
# Além do contrato: blocked_faces. walkable por célula deixaria atravessar a
# parede entre duas células caminháveis (interior e pátio); o validador e o
# campo de fluxo precisam saber quais faces bloqueiam.
class_name GeneratedMap
extends RefCounted

const SkeletonCell := preload("res://src/sim/map/skeleton_cell.gd")

const NO_MODULE := -1

var width: int
var height: int
var module_ids := PackedInt32Array()      # índice do módulo; NO_MODULE em célula do esqueleto
var rotations := PackedByteArray()        # 0..3 por célula
var surfaces := PackedByteArray()         # MapModule.SurfaceType, alimenta o multiplicador de ruído
var walkable := PackedByteArray()         # 0/1
var blocked_faces := PackedByteArray()    # bits SkeletonCell N/E/S/W: face que não se atravessa
var component_ids := PackedInt32Array()   # flood fill, usado pelo validador
var choke_cells := PackedInt32Array()     # gargalos detectados
var loot_density := PackedFloat32Array()  # normalizada 0..1 por célula
var anchors: Dictionary = {}              # base, extraction, landmarks, spawn_points
var generation_seed: int
var attempts: int


func _init(w: int, h: int) -> void:
	width = w
	height = h
	var n := w * h
	module_ids.resize(n)
	module_ids.fill(NO_MODULE)
	rotations.resize(n)
	surfaces.resize(n)
	walkable.resize(n)
	blocked_faces.resize(n)
	component_ids.resize(n)
	loot_density.resize(n)


func index(p: Vector2i) -> int:
	return p.y * width + p.x


func in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < width and p.y < height


# Passo de i para o vizinho em dir (índice de SkeletonCell.DIRS): os dois
# caminháveis e nenhuma das duas faces bloqueada. -1 se não dá.
func step(i: int, dir: int) -> int:
	var n := Vector2i(i % width, i / width) + SkeletonCell.DIRS[dir]
	if not in_bounds(n):
		return -1
	var j := index(n)
	if not walkable[i] or not walkable[j]:
		return -1
	if blocked_faces[i] & (1 << dir) or blocked_faces[j] & (1 << ((dir + 2) % 4)):
		return -1
	return j
