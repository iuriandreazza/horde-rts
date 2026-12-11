# src/data/map/module.gd
# Módulo de 1 célula (1 m) do WFC de sockets (M2-01b). Cada lado declara o
# socket da face da célula; a compatibilidade entre faces vizinhas está em
# Adjacency. Ligado ao kit modular de 15 peças do Art Bible §prédios.
class_name MapModule
extends Resource

enum Socket { STREET, SIDEWALK, WALL, YARD, DOOR, WINDOW, OPEN, CLOSED }
# Alimenta o multiplicador de ruído por célula (M2-02). Os valores do
# multiplicador são balanceamento e não vivem aqui.
enum SurfaceType { OPEN, INTERIOR, ALLEY }

@export var id: StringName
@export var north: Socket
@export var east: Socket
@export var south: Socket
@export var west: Socket
@export var surface: SurfaceType
@export var weight: float = 1.0
@export var tags: Array[StringName] = []   # "choke", "interior", "loot_rich", "landmark", "dead_end"
@export var rotations: bool = true


# Ordem N, E, S, W: a mesma de SkeletonCell.DIRS.
func sockets() -> PackedInt32Array:
	return PackedInt32Array([north, east, south, west])
