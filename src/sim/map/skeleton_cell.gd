# src/sim/map/skeleton_cell.gd
# Célula da grade de esqueleto (estágio 1 da geração procedural).
# STREET/SIDEWALK/ANCHOR/PIN são células fixas: o WFC (estágio 2) só
# preenche BLOCK e respeita ALLEY como solo caminhável.
class_name SkeletonCell
extends RefCounted

enum Type { STREET, SIDEWALK, BLOCK, ALLEY, ANCHOR, PIN }

const N_BIT := 1
const E_BIT := 2
const S_BIT := 4
const W_BIT := 8

var type: Type = Type.BLOCK
var anchor_name: StringName = &""
# Bits N/E/S/W apontando para vizinhos que o WFC não pode alterar
# (âncora, rua, calçada, fora do mapa).
var forbidden: int = 0


# PIN é solo fixo (átore/átio da âncora): o WFC não preenche, mas o
# jogador circula. Só ANCHOR (a edificação) é não caminhável.
func is_walkable() -> bool:
	match type:
		Type.STREET, Type.SIDEWALK, Type.BLOCK, Type.ALLEY, Type.PIN:
			return true
		_:
			return false
