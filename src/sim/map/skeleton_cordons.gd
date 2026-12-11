# src/sim/map/skeleton_cordons.gd
# Estágio 1, parte D: cordões de escombro. Numa grade de ruas sempre há
# outro caminho, então nenhuma célula separa base e extração (medido no
# M2-01c: zero articulações em 20 seeds). Cada cordão enche um corredor
# inteiro entre base e extração com escombro e deixa uma única passagem de
# 1 célula de largura atravessando o corredor: toda rota de evacuação passa
# por ela. Cordões são paralelos (cruzados isolariam regiões) e cada faixa
# entre cordões, ou entre cordão e borda, mantém uma avenida livre no mesmo
# eixo: sem ela, os trechos de rua transversal da faixa só se ligam pelo
# miolo das quadras (achado da revisão, 79 de 200 seeds sem rota).
class_name SkeletonCordons
extends RefCounted

const SkeletonCell := preload("res://src/sim/map/skeleton_cell.gd")
const SkeletonGrid := preload("res://src/sim/map/skeleton_grid.gd")
const SeededRNG := preload("res://src/sim/seeded_rng.gd")
const BlockProfile := preload("res://src/data/map/block_profile.gd")

# Por cordão: {"vertical": bool, "start": int, "gap": Vector2i (primeira
# célula da passagem; ela segue por corridor_width() células)}.
var cordons: Array[Dictionary] = []

var _grid: SkeletonGrid
var _profile: BlockProfile
var _rng: SeededRNG


func _init(grid: SkeletonGrid, profile: BlockProfile, rng: SeededRNG) -> void:
	_grid = grid
	_profile = profile
	_rng = rng


# Prefere o eixo de maior separação. Sem corredor elegível em nenhum eixo,
# não há cordão: o validador (M2-01c) mede gargalos e rejeita o mapa, sem
# duplicar a regra aqui.
func place(base: Vector2i, extraction: Vector2i, vertical_starts: Array[int],
		horizontal_starts: Array[int]) -> void:
	cordons = []
	var prefer_vertical := absi(extraction.x - base.x) >= absi(extraction.y - base.y)
	for vertical: bool in [prefer_vertical, not prefer_vertical]:
		var along := vertical_starts if vertical else horizontal_starts
		var across := horizontal_starts if vertical else vertical_starts
		var eligible := _eligible(base, extraction, along, vertical)
		if eligible.is_empty() or across.is_empty():
			continue
		while not eligible.is_empty() and cordons.size() < _profile.cordon_count:
			var index: int = eligible[_rng.range_int(0, eligible.size() - 1)]
			eligible.erase(index - 1)
			eligible.erase(index)
			eligible.erase(index + 1)
			_paint(along[index], vertical, across[_rng.range_int(0, across.size() - 1)])
		return


# Índices (em along) dos corredores inteiros entre base e extração. O
# primeiro e o último ficam de fora: a faixa até a borda não teria avenida.
func _eligible(base: Vector2i, extraction: Vector2i, along: Array[int], vertical: bool) -> Array[int]:
	var lo := mini(base.x, extraction.x) if vertical else mini(base.y, extraction.y)
	var hi := maxi(base.x, extraction.x) if vertical else maxi(base.y, extraction.y)
	var out: Array[int] = []
	for i in range(1, along.size() - 1):
		var start := along[i]
		if start > lo and start + _profile.corridor_width() <= hi and _clear_of_pins(start, vertical):
			out.append(i)
	return out


# Acesso de âncora termina na calçada; cordão ali o deixaria sem saída.
func _clear_of_pins(start: int, vertical: bool) -> bool:
	var span := _grid.height if vertical else _grid.width
	for t in span:
		for offset in [-1, _profile.corridor_width()]:
			var p := Vector2i(start + offset, t) if vertical else Vector2i(t, start + offset)
			if _grid.in_bounds(p.x, p.y) and _grid.cell(p.x, p.y).type == SkeletonCell.Type.PIN:
				return false
	return true


# A passagem fica na linha central da rua do corredor cruzado, ligando
# rua com rua.
func _paint(start: int, vertical: bool, cross_start: int) -> void:
	var gap_line := cross_start + _profile.sidewalk_width + _profile.street_width / 2
	var span := _grid.height if vertical else _grid.width
	for t in span:
		for offset in _profile.corridor_width():
			var p := Vector2i(start + offset, t) if vertical else Vector2i(t, start + offset)
			var c := _grid.cell(p.x, p.y)
			c.type = SkeletonCell.Type.STREET if t == gap_line else SkeletonCell.Type.RUBBLE
	var gap := Vector2i(start, gap_line) if vertical else Vector2i(gap_line, start)
	cordons.append({"vertical": vertical, "start": start, "gap": gap})
