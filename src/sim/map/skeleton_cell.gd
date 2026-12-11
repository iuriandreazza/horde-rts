# src/sim/map/skeleton_cell.gd
# Célula da grade de esqueleto (estágio 1 da geração procedural).
# STREET/SIDEWALK/ANCHOR/PIN são células fixas: o WFC (estágio 2) só
# preenche BLOCK e respeita ALLEY como solo caminhável.
class_name SkeletonCell
extends RefCounted

# RUBBLE no fim: os valores antigos não mudam (hash e testes).
enum Type { STREET, SIDEWALK, BLOCK, ALLEY, ANCHOR, PIN, RUBBLE }

const N_BIT := 1
const E_BIT := 2
const S_BIT := 4
const W_BIT := 8
const DIRS: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0),
]

var type: Type = Type.BLOCK
var anchor_name: StringName = &""
# Bits N/E/S/W apontando para vizinhos que o WFC não pode alterar
# (âncora, fora do mapa).
var forbidden: int = 0


# PIN é o pátio da âncora: o WFC não preenche, mas o jogador circula.
# ANCHOR (a edificação) e RUBBLE (cordão de escombro) bloqueiam.
func is_walkable() -> bool:
	return type != Type.ANCHOR and type != Type.RUBBLE


static func bit_for(dir: Vector2i) -> int:
	match dir:
		Vector2i(0, -1):
			return N_BIT
		Vector2i(1, 0):
			return E_BIT
		Vector2i(0, 1):
			return S_BIT
		Vector2i(-1, 0):
			return W_BIT
	push_error("SkeletonCell.bit_for: direcao invalida %s" % str(dir))
	return 0
