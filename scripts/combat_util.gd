extends RefCounted
## v0.24: общие помощники боя — список игроков (в сети их несколько), ближайший игрок, урон игроку.
## Урон локальному игроку идёт через GameState.damage_player; удалённому — через сеть (net_session.gd).
## v0.26: мёртвый или ушедший во Сон игрок — не цель; урон и отталкивание работают и по клиенту.

static func players(tree: SceneTree) -> Array:
	var out: Array = []
	if tree == null:
		return out
	for p in tree.get_nodes_in_group("player"):
		if is_instance_valid(p) and (p as Node3D).is_inside_tree() and GameState.player_hp > 0 and not GameState.is_dream():
			out.append(p)
	for p2 in tree.get_nodes_in_group("remote_player"):
		if is_instance_valid(p2) and (p2 as Node3D).is_inside_tree() and not bool(p2.get("dead")) \
				and not bool(p2.get_meta("dream", false)):
			out.append(p2)
	return out


static func all_positions(tree: SceneTree) -> Array:
	## Позиции всех игроков в Яви (свой + удалённые) — для прогрузки и «сна» сущностей.
	var out: Array = []
	if tree == null:
		return out
	var p := tree.get_first_node_in_group("player") as Node3D
	if p and p.is_inside_tree() and not GameState.is_dream():
		out.append(p.global_position)
	var ns := tree.root.get_node_or_null("NetSession")
	if ns and ns.has_method("remote_wake_positions") and ns.is_host():
		out.append_array(ns.remote_wake_positions())
	return out


static func all_wake_players(tree: SceneTree) -> Array:
	## Все живые игроки в Яви (свой + удалённые) — для света в руке и зон поражения.
	var out: Array = []
	if tree == null:
		return out
	var me := tree.get_first_node_in_group("player") as Node3D
	if me and me.is_inside_tree() and not GameState.is_dream() and GameState.player_hp > 0:
		out.append(me)
	for av in tree.get_nodes_in_group("remote_player"):
		if is_instance_valid(av) and (av as Node3D).is_inside_tree() and not bool(av.get_meta("dream", false)) and not bool(av.get("dead")):
			out.append(av)
	return out


static func holds_light(p: Node) -> String:
	## Что игрок держит в руке («torch»/«lantern»/""): свой — из инвентаря, чужой — из сетевого состояния.
	if p == null:
		return ""
	var it := ""
	if is_local(p):
		it = "torch" if GameState.selected_is("torch") else ("lantern" if GameState.selected_is("lantern") else "")
	else:
		it = str(p.get_meta("item", ""))
	return it if it in ["torch", "lantern"] else ""


static func on_floor(p: Node) -> bool:
	if p is CharacterBody3D:
		return (p as CharacterBody3D).is_on_floor()
	# аватар другого игрока — флаг из его состояния (иначе волну нельзя перепрыгнуть)
	return bool(p.get_meta("on_floor", true)) if p != null else true


static func vel(p: Node) -> Vector3:
	return p.get("velocity") if p != null and "velocity" in p else Vector3.ZERO


static func nearest_player(tree: SceneTree, pos: Vector3) -> Node3D:
	var best: Node3D = null
	var bd := INF
	for p in players(tree):
		var d := (p as Node3D).global_position.distance_squared_to(pos)
		if d < bd:
			bd = d
			best = p
	return best


static func is_local(p: Node) -> bool:
	return p != null and p.is_in_group("player")


static func hurt(p: Node, amount: int, source: String, origin: Vector3 = Vector3.INF) -> int:
	if p == null or amount <= 0:
		return 0
	if is_local(p):
		if origin != Vector3.INF:
			GameState.hit_from(origin)
		return GameState.damage_player(amount, source)
	var net := p.get_tree().get_first_node_in_group("net_session") if p.is_inside_tree() else null
	if net and net.has_method("hurt_remote"):
		net.hurt_remote(p, amount, source, origin)
		return amount
	return 0


static func hurt_any(p: Node, amount: int, source: String, origin: Vector3 = Vector3.INF, knock: Vector3 = Vector3.ZERO) -> int:
	## Урон любому игроку (локальному — сразу, удалённому — по сети) + откидывание.
	var dealt := hurt(p, amount, source, origin)
	if dealt > 0 and knock != Vector3.ZERO:
		push(p, knock)
	return dealt


static func push(p: Node, v: Vector3) -> void:
	if p != null and is_local(p) and "velocity" in p:
		p.velocity += v
	# удалённому откидывание уходит вместе с уроном на его машину (origin уже задаёт направление)
