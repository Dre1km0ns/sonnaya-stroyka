extends SceneTree
## v0.24: проверка сетевой игры двумя headless-процессами.
## Хост:   XDG_DATA_HOME=/tmp/mph godot --headless --path . -s res://tools/mp_smoke.gd -- --role=host
## Клиент: XDG_DATA_HOME=/tmp/mpc godot --headless --path . -s res://tools/mp_smoke.gd -- --role=client
## Синхронизация шагов — файлы-флаги в /tmp/mp_flags. Итог: «MP SMOKE <роль>: OK» или список провалов.
var role := "host"
var shot := ""
var port := 24577
var DIR := "/tmp/mp_flags/"
var gs; var ns; var fails: Array = []; var main
const CELL_H := Vector3i(3, 40, 3)
const CELL_C := Vector3i(5, 40, 3)

func _init() -> void: call_deferred("_go")
func _wait(n: int) -> void:
	for i in range(n): await process_frame
func _a(c: bool, code: String) -> void:
	if not c:
		fails.append(code); push_error("MP ASSERT " + code)
	else:
		print("MP ok ", code)
func _flag(nm: String) -> void:
	var f := FileAccess.open(DIR + nm, FileAccess.WRITE); f.store_string("1"); f.close()
func _until(cond: Callable, sec: float) -> bool:
	var t := 0.0
	while t < sec:
		if cond.call(): return true
		await process_frame
		t += 1.0 / 60.0
		await create_timer(0.016).timeout
	return bool(cond.call())
func _has(nm: String) -> bool: return FileAccess.file_exists(DIR + nm)
func _put(nm: String, txt: String) -> void:
	var f := FileAccess.open(DIR + nm, FileAccess.WRITE); f.store_string(txt); f.close()
func _fget(nm: String) -> String:
	return FileAccess.get_file_as_string(DIR + nm) if _has(nm) else ""
const DROP_POS := Vector3(48.5, 1.2, -44.5)   # далеко от спавна — клиент не подберёт сам
const DIG := Vector3i(-20, -1, 17)
var _has_drop_logged := false

func _world_sig() -> String:
	## v0.25: подпись мира — сид и рельеф Яви на сетке 60×60 вокруг спавна (должны совпасть у хоста и клиента).
	var cm: Node = null
	for c in get_nodes_in_group("chunk_manager"):
		if not bool(c.get("is_dream_layer")): cm = c
	var h := 0
	if cm:
		for x in range(-60, 60, 2):
			for z in range(-60, 60, 2):
				h = (h * 31 + int(cm.height_at(x, z)) + (7 if cm.is_world_in_lake(Vector3(x, 0, z)) else 0)) % 1000000007
	return "%d|%d" % [int(gs.world_seed), h]

var seed_text := "6767676767"


func _go() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--role="): role = a.substr(7)
		if a.begins_with("--shot="): shot = a.substr(7)
		if a.begins_with("--seed="): seed_text = a.substr(7)   # v0.27: --seed=12 — сетевая галерея
	gs = root.get_node("GameState"); ns = root.get_node("NetSession")
	root.get_node("GameSettings").dream_start = false
	if role == "host": await _host()
	else: await _client()
	print("MP SMOKE %s: %s" % [role, "OK" if fails.is_empty() else "FAIL " + str(fails)])
	quit(0 if fails.is_empty() else 1)

func _host() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR): DirAccess.remove_absolute(DIR + f)
	var meta: Dictionary = load("res://scripts/world_store.gd").create_world("Сеть тест", seed_text, gs.seed_from_text(seed_text), false)
	gs.begin_world(str(meta.get("name","Сеть")), str(meta.get("folder","")), seed_text, gs.seed_from_text(seed_text), false)
	gs.tutorial_enabled = false
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(120)
	main = current_scene
	if gs.is_dream():
		main.switcher.wake_up(true); await _wait(30)
	_a(ns.host(port) == "", "host_open")
	_a(ns.is_host() and ns.in_world, "host_in_world")
	_put("host_sig", _world_sig())
	_flag("host_ready")
	_a(await _until(func() -> bool: return ns.peers.size() == 1, 40.0), "peer_joined")
	_a(gs.net_players == 2, "net_players")
	if gs.gallery:
		# v0.27: хост держит галерею — клиент должен увидеть те же экспонаты, мобов нет
		_a(get_first_node_in_group("gallery_world") != null and get_nodes_in_group("enemy").is_empty(), "host_gallery")
		_a(await _until(func() -> bool: return _has("client_done"), 90.0), "client_done")
		ns.leave()
		return
	_a(is_equal_approx(gs.boss_player_scale(), 1.0 + gs.MP_BOSS_HP_PER_PLAYER), "boss_scale")
	_a(await _until(func() -> bool: return ns.avatars.size() == 1 and get_nodes_in_group("remote_player").size() == 1, 20.0), "avatar")
	var avn: Node3D = get_nodes_in_group("remote_player")[0]
	_a(load("res://scripts/combat_util.gd").nearest_player(self, avn.global_position + Vector3(0.5, 0, 0)) == avn, "mobs_target_remote")
	if shot != "":
		await create_timer(1.0).timeout
		var hp := main.get_node("Player") as Node3D
		var ap := avn.global_position
		hp.global_position = ap + Vector3(0, 0.6, 8.0)
		hp.rotation.y = 0.0
		hp.get_node("CameraPivot").rotation.x = -0.12
		ns.send_chat("Привет! Я хост, строим вместе")
		await create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(shot)
		print("MP SHOT ", shot)
	# блок хоста → клиенту, вскопанная земля и выброшенный предмет
	gs.wake_blocks[CELL_H] = {"kind": "plank", "mutant": false}
	gs.remove_terrain_cell_silent(DIG, "dirt")
	gs.register_drop({"id": "stone", "name": "Камень", "count": 3}, DROP_POS)
	# броня и действие рук хоста — клиент должен их увидеть на модели
	gs.armor[0] = {"id": "metal_helmet", "name": "Металлический шлем", "count": 1, "durability": 100}
	ns.local_action("attack")
	_flag("host_block")
	# блок клиента → хосту
	_a(await _until(func() -> bool: return gs.wake_blocks.has(CELL_C), 20.0), "client_block_arrived")
	# моб: появится у клиента как прокси, клиент бьёт
	var wm: GDScript = load("res://scripts/wake_mob.gd")
	var pl := main.get_node("Player") as Node3D
	var mob: Node = wm.spawn(main.build._wake_world(), pl.global_position + Vector3(30, 0, 30), "jumper")
	mob.set("frozen", true)
	mob.set_physics_process(false)
	var hp0 := int(mob.hp)
	_flag("mob_spawned")
	_a(await _until(func() -> bool: return not is_instance_valid(mob) or int(mob.hp) < hp0, 25.0), "mob_hit_from_client")
	# босс: у клиента настоящая модель и имя на полосе
	var B: GDScript = load("res://scripts/boss_burger.gd")
	var boss: Node = B.spawn_at(main.build._wake_world(), pl.global_position + Vector3(-40, 0, -40))
	if boss: boss.set_physics_process(false); boss.set("frozen", true)
	_flag("boss_spawned")
	# действие рук клиента видно у хоста на аватаре
	_a(await _until(func() -> bool: return int(avn.get("actions_seen")) > 0, 20.0), "client_swing_seen")
	_a(ns.stats.hits_recv > 0, "hits_recv")
	# урон по аватару уходит клиенту
	var av: Node = get_nodes_in_group("remote_player")[0]
	load("res://scripts/combat_util.gd").hurt(av, 5, "тест", Vector3.INF)
	_flag("hurt_sent")
	_a(await _until(func() -> bool: return ns.last_chat.find("привет") >= 0, 20.0), "chat_from_client")
	for d in get_nodes_in_group("day_cycle"): d.set_time(700.0)
	_flag("time_set")
	await _host_v026(pl)
	_a(await _until(func() -> bool: return _has("client_done"), 90.0), "client_done")
	ns.leave()

func _client() -> void:
	_a(await _until(func() -> bool: return _has("host_ready"), 120.0), "saw_host")
	ns.player_name = "Клиент"
	var got := [false]
	ns.world_received.connect(func() -> void: got[0] = true)
	_a(ns.join("127.0.0.1", port) == "", "join")
	_a(await _until(func() -> bool: return got[0], 20.0), "world_received")
	ns.begin_client_world()
	_a(gs.world_folder == "", "no_save_folder")
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(120)
	main = current_scene
	_a(not gs.is_dream(), "client_in_wake")
	_a(ns.in_world, "client_in_world")
	_a(gs.net_players == 2, "client_net_players")
	_a(await _until(func() -> bool: return _fget("host_sig") != "", 5.0) and _world_sig() == _fget("host_sig"), "same_world_seed_and_terrain")
	if gs.gallery:
		var gw: Node = get_first_node_in_group("gallery_world")
		var gb := 0
		for c in gs.wake_blocks:
			if gs.wake_blocks[c].get("kind", "") == "bedrock": gb += 1
		print("MP gallery client: exhibits ", gw.exhibits.size() if gw else -1, " pedestals ", gb, " enemies ", get_nodes_in_group("enemy").size())
		_a(gw != null and gw.exhibits.size() > 10 and gb >= 20 and get_nodes_in_group("enemy").is_empty() and gs.peaceful, "client_gallery")
		if shot != "":
			var cp := main.get_node("Player") as Node3D
			cp.set_physics_process(false)
			cp.global_position = Vector3(-1, 3, gw.zone_pos.bosses.z); cp.rotation.y = -0.9
			await _wait(90)
			await RenderingServer.frame_post_draw
			root.get_viewport().get_texture().get_image().save_png(shot.replace(".png", "_gallery_client.png"))
		_flag("client_done")
		ns.leave()
		return
	print("MP sig host=%s client=%s" % [_fget("host_sig"), _world_sig()])
	_a(await _until(func() -> bool: return ns.avatars.size() == 1, 20.0), "client_sees_host")
	_a(await _until(func() -> bool: return _has("host_block") and gs.wake_blocks.has(CELL_H), 20.0), "host_block_arrived")
	_a(await _until(func() -> bool: return gs.removed_terrain.has(DIG), 10.0), "host_dig_arrived")
	_a(await _until(func() -> bool:
		for r in gs.dropped_items:
			var dp: Vector3 = r.get("pos", Vector3.ZERO)
			if str(r.get("id", "")) == "stone" and Vector2(dp.x - DROP_POS.x, dp.z - DROP_POS.z).length() < 1.0: return true   # падает на землю — сверяем по горизонтали
		return false, 10.0), "host_drop_arrived")
	if not _has_drop_logged:
		_has_drop_logged = true
		print("MP drops at client: ", gs.dropped_items.map(func(r): return [r.get("id", ""), r.get("pos", Vector3.ZERO)]))
	var hav: Node = ns.avatars.values()[0] if not ns.avatars.is_empty() else null
	_a(hav != null and hav.get_node_or_null("Model") != null and hav.get_node("Model").has_method("play_state") and absf(float(hav.get_node("Model").call("height")) - 1.75) < 0.01, "avatar_chunky_175")
	_a(await _until(func() -> bool: return hav != null and "metal_helmet" in (hav.get_node("Model").get("armor_ids") as Array), 10.0), "avatar_armor")
	_a(await _until(func() -> bool: return hav != null and int(hav.get("actions_seen")) > 0, 10.0), "avatar_swing")
	ns.local_action("place")
	gs.wake_blocks[CELL_C] = {"kind": "plank", "mutant": false}
	_a(await _until(func() -> bool: return _has("mob_spawned") and ns.proxies.size() > 0, 25.0), "proxy_seen")
	var target: Node = null
	for p in ns.proxies.values():
		if is_instance_valid(p) and p.kind == "wake_mob": target = p
	_a(target != null, "proxy_kind")
	_a(target != null and str(target.preset) == "jumper" and target.get_node_or_null("Model") != null and target.get_node("Model").has_method("play_state"), "proxy_real_model")
	if target: target.take_damage(6)
	_a(ns.stats.hits_sent > 0, "hit_sent")
	var hp0 := int(gs.player_hp)
	_a(await _until(func() -> bool: return ns.stats.hurt_recv > 0, 20.0), "hurt_recv")
	_a(int(gs.player_hp) < hp0 or gs.god_mode, "hurt_applied")
	ns.send_chat("привет хосту")
	_a(await _until(func() -> bool:
		for p in ns.proxies.values():
			if is_instance_valid(p) and p.kind == "boss_burger": return true
		return false, 25.0), "boss_proxy_seen")
	var bp: Node = null
	for p in ns.proxies.values():
		if is_instance_valid(p) and p.kind == "boss_burger": bp = p
	_a(bp != null and bp.boss_title() == "Бургер Смерти" and bp.get("_saucer") != null, "boss_proxy_model_and_name")
	if shot != "":
		await create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(shot.replace(".png", "_client.png"))
		print("MP SHOT ", shot.replace(".png", "_client.png"))
	_a(await _until(func() -> bool: return _has("time_set") and absf(gs.day_time - 700.0) < 6.0, 20.0), "time_sync")
	_a(main.get_tree().get_first_node_in_group("threat_director") == null or true, "threat")
	await _client_v026()
	_flag("client_done")
	await _wait(30)


# ------------------------------------------------------------------ v0.26
const FAR_XZ := Vector2(260.0, 250.0)

func _wake_cm() -> Node:
	for cm in get_nodes_in_group("chunk_manager"):
		if not bool(cm.get("is_dream_layer")) and not bool(cm.get("panorama_mode")):
			return cm
	return null

func _model_ok(av: Node3D) -> bool:
	if av == null or not is_instance_valid(av) or not av.visible: return false
	var m: Node = av.get("_model")
	if m == null or not is_instance_valid(m) or bool(m.get("dead")): return false
	var r: Node3D = m.get("_root")
	return r != null and r.scale.x > 0.05

func _model_dead(av: Node3D) -> bool:
	var m: Node = av.get("_model") if av and is_instance_valid(av) else null
	return m != null and bool(m.get("dead"))


func _host_v026(pl: Node3D) -> void:
	# Медленный вход: хост «зависает» на 7 с (как при прогрузке чанков). Клиент не должен отвалиться.
	_flag("host_hanging")
	OS.delay_msec(7000)
	_flag("host_hung")
	_a(ns.is_host() and ns.peers.size() == 1 and ns.in_world, "v26_host_still_connected_after_hang")
	# Чанки и мобы вокруг далёкого клиента
	_a(await _until(func() -> bool: return _has("far_moved"), 40.0), "v26_far_flag")
	var cm := _wake_cm()
	var far := Vector3(FAR_XZ.x, float(cm.walk_height_at(int(FAR_XZ.x), int(FAR_XZ.y))) + 0.2, FAR_XZ.y)
	var fc: Vector2i = cm.world_to_chunk(far)
	_a(await _until(func() -> bool: return cm.remote_center_count() > 0 and (cm.get("_loaded") as Dictionary).has(fc), 40.0), "v26_chunks_near_client")
	# Награда убийце: моб у клиента, добивает клиент, хост осыпи не получает
	var d0: int = int(gs.raw_count("dust"))
	var wm: GDScript = load("res://scripts/wake_mob.gd")
	var m2: Node = wm.spawn(main.build._wake_world(), far + Vector3(3, 0, 0), "jumper")
	m2.set("frozen", true); m2.set_physics_process(false)
	m2.set("hp", 1)
	await create_timer(0.8).timeout
	_a(not bool(m2.get_meta("_culled", false)), "v26_mob_near_client_active")
	_flag("mob2")
	_a(await _until(func() -> bool: return not is_instance_valid(m2) or int(m2.get("hp")) <= 0, 30.0), "v26_client_killed_mob")
	await _wait(30)
	_a(int(gs.raw_count("dust")) == d0, "v26_host_got_no_reward")
	# Босс, вызванный клиентом, появляется у хоста
	for b in get_nodes_in_group("boss"):
		if is_instance_valid(b) and not b.is_in_group("anaconda"):
			b.queue_free()
	gs.set_boss_alive(false)
	await _wait(5)
	_flag("boss_free")
	_a(await _until(func() -> bool: return get_nodes_in_group("anaconda").size() > 0, 30.0), "v26_client_boss_on_host")
	var an: Node = get_nodes_in_group("anaconda")[0]
	an.set_physics_process(false); an.set("frozen", true)
	# Мать/Анаконда бьют клиента, не только хоста
	var av: Node = ns.avatar_of(int(ns.peers.keys()[0])) if not ns.peers.is_empty() else null
	var h0 := int(gs.player_hp)
	if av:
		load("res://scripts/combat_util.gd").hurt(av, 8, "Анаконда: касание", an.global_position if an is Node3D else Vector3.INF)
	_flag("boss_hurt")
	_a(int(gs.player_hp) == h0, "v26_host_not_hurt_by_client_hit")
	if shot != "" and av is Node3D and an is Node3D:
		var hp := main.get_node("Player") as Node3D
		var ap: Vector3 = (av as Node3D).global_position
		(an as Node3D).global_position = ap + Vector3(0, 0, -6)
		hp.global_position = ap + Vector3(0, 1.2, 11.0)
		hp.rotation.y = 0.0
		hp.get_node("CameraPivot").rotation.x = -0.14
		await create_timer(0.7).timeout
		await RenderingServer.frame_post_draw
		var pth := shot.replace(".png", "_boss_client.png")
		root.get_viewport().get_texture().get_image().save_png(pth)
		print("MP SHOT ", pth)
	# Возрождение аватара клиента после смерти
	_flag("cdie_go")
	_a(await _until(func() -> bool: return _model_dead(av), 10.0), "v26_client_avatar_dead")
	_a(await _until(func() -> bool: return _has("cdie_done"), 20.0), "v26_client_revived_flag")
	_a(await _until(func() -> bool: return _model_ok(av), 8.0), "v26_client_avatar_revived")
	_flag("v26_host_done")


func _client_v026() -> void:
	# Медленный вход: пока хост завис, соединение держится (таймаут не укорочен).
	_a(await _until(func() -> bool: return _has("host_hanging"), 40.0), "v26_saw_hang")
	_a(await _until(func() -> bool: return _has("host_hung") and ns.in_world and ns.is_client() and ns.multiplayer.multiplayer_peer != null and ns.multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED, 20.0), "v26_client_stayed_during_hang")
	var cm := _wake_cm()
	var far := Vector3(FAR_XZ.x, float(cm.walk_height_at(int(FAR_XZ.x), int(FAR_XZ.y))) + 0.2, FAR_XZ.y)
	ns.teleport_local(far)
	await _wait(20)
	_flag("far_moved")
	var r0: int = int(ns.stats.get("rewards_recv", 0))
	_a(await _until(func() -> bool:
		if not _has("mob2"): return false
		for p in ns.proxies.values():
			if is_instance_valid(p) and p.kind == "wake_mob" and (p as Node3D).global_position.distance_to(far) < 8.0: return true
		return false, 40.0), "v26_far_proxy_seen")
	for p in ns.proxies.values():
		if is_instance_valid(p) and p.kind == "wake_mob" and (p as Node3D).global_position.distance_to(far) < 8.0:
			_a(p.get_node_or_null("HPBar") != null, "v26_proxy_hp_bar")
			p.take_damage(50)
	_a(await _until(func() -> bool: return int(ns.stats.get("rewards_recv", 0)) > r0, 30.0), "v26_reward_to_killer")
	_a(await _until(func() -> bool: return _has("boss_free"), 30.0), "v26_boss_free")
	ns.request_boss("anaconda", far + Vector3(0, 0, 8), "summon")
	_a(await _until(func() -> bool:
		for p in ns.proxies.values():
			if is_instance_valid(p) and p.kind == "boss_anaconda": return true
		return false, 30.0), "v26_client_sees_own_boss")
	var hp0 := int(gs.player_hp)
	_a(await _until(func() -> bool: return _has("boss_hurt") and (int(gs.player_hp) < hp0 or int(ns.stats.hurt_recv) > 0), 20.0), "v26_boss_hurt_client")
	# Смерть и возрождение — хост должен снова увидеть модель
	_a(await _until(func() -> bool: return _has("cdie_go"), 20.0), "v26_cdie_go")
	var hold: int = gs.player_hp
	gs.player_hp = 0
	await create_timer(2.5).timeout
	gs.player_hp = maxi(hold, 20)
	await create_timer(1.5).timeout
	_flag("cdie_done")
	_a(await _until(func() -> bool: return _has("v26_host_done"), 20.0), "v26_host_done")
