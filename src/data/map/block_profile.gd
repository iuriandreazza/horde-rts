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

@export_group("cordoes")
@export var cordon_count: int = 2

@export_group("lotes")
@export var lot_min: int = 6
@export var lot_max: int = 11
@export var lot_setback: int = 1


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
	# Calçada >= 1: o WFC exige calçada entre rua e quadra (nenhum módulo
	# encara a rua diretamente).
	if anchor_size < 1 or street_width < 1 or sidewalk_width < 1:
		errors.append("anchor_size, street_width e sidewalk_width >= 1")
	if scrap_zone_count < 0 or landmark_min < 0:
		errors.append("contagens de âncora negativas")
	for chance in [alley_chance, alley_through_chance, alley_horizontal_chance]:
		if chance < 0.0 or chance > 1.0:
			errors.append("chances de beco fora de [0, 1]")
			break
	if anchor_size + 2 > block_min:
		errors.append("anchor_size + anel de pinos não cabe em block_min")
	if alley_min_width < 1 or alley_min_width > alley_max_width:
		errors.append("alley_min_width/alley_max_width inconsistentes")
	# Beco precisa de margem de 1 célula de cada lateral da quadra.
	if alley_max_width + 2 > block_min:
		errors.append("alley_max_width + margens não cabe em block_min")
	if alley_dead_end_min < 1 or alley_dead_end_min > alley_dead_end_max:
		errors.append("alley_dead_end_min/alley_dead_end_max inconsistentes")
	if cordon_count < 1:
		errors.append("cordon_count >= 1")
	errors.append_array(_lot_errors())
	return errors


func _lot_errors() -> PackedStringArray:
	var errors := PackedStringArray()
	# Prédio = lote menos o recuo; precisa de lado >= 3 para ter porta fora
	# do canto (nenhum módulo de canto tem porta).
	if lot_setback < 1 or lot_min - 2 * lot_setback < 3:
		errors.append("lot_setback >= 1 e lot_min - 2*lot_setback >= 3")
	# Um lado maior que lot_max sempre cabe em dois lotes >= lot_min.
	if lot_max + 1 < 2 * lot_min:
		errors.append("lot_max+1 < 2*lot_min")
	# Quadra menor que um lote ficaria sem prédio nenhum.
	if block_min < lot_min:
		errors.append("block_min < lot_min")
	return errors


# Quantos marcos podem existir de fato: limitado também pelos nomes.
func effective_landmark_max() -> int:
	return mini(landmark_max, landmark_names.size())
