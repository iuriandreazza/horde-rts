# src/data/map/block_profile.gd
# Parâmetros do esqueleto de quarteirão. Dados, não código: o designer
# edita o .tres, o SkeletonGen lê (AGENTS.md 3).
class_name BlockProfile
extends Resource

@export var map_width: int = 128
@export var map_height: int = 128

@export_group("ruas")
@export var street_width: int = 3
@export var sidewalk_width: int = 1

@export_group("quadras")
@export var block_min: int = 8
@export var block_max: int = 24

@export_group("becos")
@export var alley_min_width: int = 1
@export var alley_max_width: int = 2
@export var alley_chance: float = 0.5
@export var alley_through_chance: float = 0.5
@export var alley_horizontal_chance: float = 0.5
@export var alley_dead_end_min: int = 4
@export var alley_dead_end_max: int = 12

@export_group("ancoras")
@export var landmark_names: Array[StringName] = [
	&"mercado", &"escola", &"igreja", &"posto", &"farmacia",
]
@export var landmark_min: int = 3
@export var landmark_max: int = 5
@export var scrap_zone_count: int = 3
@export var anchor_size: int = 3


func corridor_width() -> int:
	return street_width + 2 * sidewalk_width


# Erros de configuração que impediriam gerar um esqueleto válido.
# Vazio = perfil utilizável.
func validation_errors() -> PackedStringArray:
	var errors := PackedStringArray()
	# Um bloco maior que block_max precisa sempre caber em dois blocos
	# válidos + 1 corredor, senão o particionamento de eixo não fecha.
	if block_max + 1 < 2 * block_min + corridor_width():
		errors.append("block_max+1 < 2*block_min + corredor")
	if mini(map_width, map_height) < block_min:
		errors.append("mapa menor que block_min")
	if landmark_names.size() < landmark_min or landmark_min > landmark_max:
		errors.append("landmark_names/landmark_min/landmark_max inconsistentes")
	if anchor_size + 2 > block_min:
		errors.append("anchor_size + anel de pinos não cabe em block_min")
	return errors
