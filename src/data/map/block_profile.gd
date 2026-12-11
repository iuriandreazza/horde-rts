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
@export var alley_max_dead_end: int = 12

@export_group("ancoras")
@export var landmark_min: int = 3
@export var landmark_max: int = 5
@export var scrap_zone_count: int = 3
@export var anchor_size: int = 3
