extends SceneTree
## Кадры v0.26: Мать и Анаконда бьют игрока, полоска HP, сетевой кадр делается отдельно (mp_smoke --shot).
## DISPLAY=:77 godot --path . --rendering-method gl_compatibility -s res://tools/v026_screens.gd -- --out=/workspace/shots/v026
var OUT := "/workspace/shots/v026/"
var gs; var main; var player; var build
func _init() -> void: call_deferred("_go")
func _wait(n: int) -> void:
	for i in range(n): await process_frame
func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(OUT + name)
	print("SHOT ", name)
func _look(pos: Vector3, yaw: float, pitch: float) -> void:
	player.global_position = pos; player.rotation.y = yaw
	player.get_node("CameraPivot").rotation.x = pitch
func _go() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): OUT = a.substr(6).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(OUT)
	root.get_node("GameSettings").dream_start = false
	change_scene_to_file("res://scenes/main_menu.tscn")
	await _wait(60)
	var mm = current_scene
	mm._show("create"); mm._name_edit.text = "Кадры v0.26"; mm._seed_edit.text = "6767676767"
	mm._difficulty.select(1); mm._update_diff_info()
	await _wait(10)
	mm._create_world()
	await _wait(180)
	gs = root.get_node("GameState"); main = current_scene; player = main.get_node("Player"); build = main.build
	gs.skip_tutorial()
	if gs.is_dream():
		main.switcher.wake_up(true); await _wait(60)
		var ui = get_first_node_in_group("transfer_result_ui")
		if ui and ui.panel.visible: ui.close()
	var host: Node3D = build._wake_world()
	var ground: Vector3 = player.global_position
	ground.y = 0
	for cm in get_nodes_in_group("chunk_manager"):
		if not bool(cm.get("is_dream_layer")) and cm.has_method("walk_height_at"):
			ground.y = float(cm.walk_height_at(int(ground.x), int(ground.z)))
			break
	# Мать блоков перед игроком
	var mother: Node3D = load("res://scripts/block_mother.gd").spawn_near(host, Vector3i(int(ground.x), int(ground.y), int(ground.z) - 8))
	if mother:
		mother.set_physics_process(false); mother.set("frozen", true)
		mother.global_position = ground + Vector3(0, 0.1, -8)
		_look(ground + Vector3(0, 1.6, 2.5), 0.0, -0.18)
		await _wait(20)
		await _shot("01_mother.png")
		# удар по игроку
		if mother.has_method("_hurt"):
			mother.call("_hurt", player, 12, "слэм", 4.0)
		await _wait(20)
		await _shot("02_mother_hit.png")
		mother.queue_free(); gs.set_boss_alive(false); await _wait(8)
	# Анаконда
	var ana: Node3D = load("res://scripts/boss_anaconda.gd").spawn_at(host, ground + Vector3(0, 0, -8), "summon")
	if ana:
		ana.set_physics_process(false); ana.set("frozen", true)
		# вынуть из земли, как в lineup, чтобы было видно тело
		var hd: Node3D = ana.get("_head")
		if hd:
			hd.position = Vector3(0, 2.2, 0)
			hd.rotation.y = PI
		var segs: Array = ana.get("_segs")
		for i in segs.size():
			(segs[i] as Node3D).position = Vector3(sin(i * 0.45) * 1.1, 0.8 - minf(i, 4) * 0.08, -(i + 1) * 0.95)
		_look(ground + Vector3(0, 1.7, 6.5), 0.0, -0.12)
		await _wait(20)
		await _shot("03_anaconda.png")
		if ana.has_method("_contact"):
			# голова рядом с игроком — контакт срабатывает
			if hd:
				hd.global_position = player.global_position + Vector3(0, 1.0, -1.2)
			ana.set("_contact_cd", 0.0)
			ana.call("_contact", player)
		await _wait(16)
		await _shot("04_anaconda_hit.png")
		ana.queue_free(); gs.set_boss_alive(false)
	print("V026 SCREENS DONE")
	quit()
