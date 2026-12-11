# src/sim/map/map_graph.gd
# Consultas de grafo sobre um GeneratedMap: nós = células caminháveis,
# arestas = GeneratedMap.step (respeita faces bloqueadas). Iterativo: a
# recursão do GDScript estoura em 16k células.
class_name MapGraph
extends RefCounted

const GeneratedMap := preload("res://src/sim/map/generated_map.gd")

const UNREACHED := -1


# Rotula map.component_ids (UNREACHED em célula não caminhável). Devolve a
# quantidade de componentes.
static func label_components(map: GeneratedMap) -> int:
	map.component_ids.fill(UNREACHED)
	var count := 0
	for i in map.component_ids.size():
		if map.walkable[i] and map.component_ids[i] == UNREACHED:
			var reached := distances(map, i)
			for j in reached.size():
				if reached[j] != UNREACHED:
					map.component_ids[j] = count
			count += 1
	return count


# BFS em passos de célula a partir de from; UNREACHED onde não chega.
static func distances(map: GeneratedMap, from: int) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(map.width * map.height)
	dist.fill(UNREACHED)
	dist[from] = 0
	var queue := PackedInt32Array([from])
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		for dir in 4:
			var j := map.step(i, dir)
			if j >= 0 and dist[j] == UNREACHED:
				dist[j] = dist[i] + 1
				queue.append(j)
	return dist


# Pontos de articulação que separam from de to: removido qualquer um deles,
# to fica inalcançável. Tarjan iterativo com raiz em from; p separa se um
# filho v tem low[v] >= disc[p] e to está na subárvore de v. Vazio se to é
# inalcançável (o chamador checa isso antes).
static func separating_cuts(map: GeneratedMap, from: int, to: int) -> PackedInt32Array:
	var n := map.width * map.height
	var disc := _filled(n, UNREACHED)
	var low := _filled(n, UNREACHED)
	var fin := _filled(n, UNREACHED)
	var parent := _filled(n, UNREACHED)
	var next_dir := PackedByteArray()
	next_dir.resize(n)
	disc[from] = 0
	low[from] = 0
	var timer := 1
	var stack := PackedInt32Array([from])
	var cuts := PackedInt32Array()
	while not stack.is_empty():
		var v := stack[stack.size() - 1]
		if next_dir[v] < 4:
			var w := map.step(v, next_dir[v])
			next_dir[v] += 1
			if w < 0:
				continue
			if disc[w] == UNREACHED:
				parent[w] = v
				disc[w] = timer
				low[w] = timer
				timer += 1
				stack.append(w)
			elif w != parent[v]:
				low[v] = mini(low[v], disc[w])
			continue
		stack.resize(stack.size() - 1)
		fin[v] = timer - 1
		var p := parent[v]
		if p == UNREACHED:
			continue
		low[p] = mini(low[p], low[v])
		var holds_to := disc[to] != UNREACHED and disc[v] <= disc[to] and disc[to] <= fin[v]
		if p != from and low[v] >= disc[p] and holds_to:
			cuts.append(p)
	return cuts


# Célula caminhável mais próxima de p (âncora não é caminhável; a rota parte
# do pátio dela). Anéis de Chebyshev em ordem fixa: determinístico.
static func nearest_walkable(map: GeneratedMap, p: Vector2i) -> int:
	for radius in maxi(map.width, map.height):
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				var q := p + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) == radius and map.in_bounds(q) and map.walkable[map.index(q)]:
					return map.index(q)
	return UNREACHED


static func _filled(n: int, value: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(n)
	out.fill(value)
	return out
