extends SceneTree
## v0.28: время боя с Анакондой (TTK) в настоящей сцене, настоящий босс, урон только светом.
## godot --headless --fixed-fps 60 --path . -s res://tools/v028_anaconda_ttk.gd -- [--runs=4] [--diff=normal|expert|both] [--layout=3|4]
## Типичная расстановка: 3 факела треугольником (радиус 3 м) вокруг игрока. Игрок переминается у центра (0.3–1.4 м, по сиду) с мечом
## (меч ей урона не наносит — проверяется), сломанный факел ставит заново через 1.5 с (запас факелов есть).
## Игрок бессмертен (god_mode), чтобы смерть не обрывала замер. Бой ночью с 23:05 (до рассвета 415 с).
## Пишет benchmarks/v028_anaconda_ttk.json и строки «TTK …».
var gs; var main; var player; var build
const LIMIT := 400.0
const SWING := 0.5

func _init() -> void: call_deferred("_go")

func _arg(n: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % n): return a.substr(n.length() + 3)
	return d

func _go() -> void:
	root.get_node("GameSettings").dream_start = false
	var meta: Dictionary = load("res://scripts/world_store.gd").create_world("TTK", "ttk", 424242, false)
	gs = root.get_node("GameState")
	gs.begin_world(str(meta.get("name", "TTK")), str(meta.get("folder", "")), "ttk", 424242, false)
	gs.tutorial_enabled = false
	change_scene_to_file("res://scenes/main.tscn")
	for i in 150: await process_frame
	main = current_scene; player = main.get_node("Player"); build = main.build
	if gs.is_dream():
		main.switcher.wake_up(true)
		for i in 60: await process_frame
	gs.skip_tutorial()
	var runs := int(_arg("runs", "4"))
	var dsel := _arg("diff", "both")
	var diffs: Array = ["normal", "expert"] if dsel == "both" else [dsel]
	var rows: Array = []
	var summary := {}
	for d in diffs:
		var ts: Array = []
		for r in runs:
			var row: Dictionary = await _fight(d, 7000 + r)
			rows.append(row)
			if row.end == "killed": ts.append(float(row.t))
		var avg := 0.0
		for t in ts: avg += t
		avg = avg / maxf(1.0, ts.size())
		summary[d] = {"kills": ts.size(), "runs": runs, "avg": snappedf(avg, 0.1), "min": snappedf(ts.min() if ts.size() > 0 else 0.0, 0.1), "max": snappedf(ts.max() if ts.size() > 0 else 0.0, 0.1)}
		print("TTK %s: убийств %d/%d · ср %.1f с · мин %.1f · макс %.1f" % [d, ts.size(), runs, avg, summary[d].min, summary[d].max])
	var f := FileAccess.open("res://benchmarks/v028_anaconda_ttk.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"summary": summary, "rows": rows}, "  ")); f.close()
	print("TTK DONE")
	root.get_node("GameSettings").safe_quit(0)

func _floor_cell(p: Vector3) -> Vector3i:
	var y := floori(p.y)
	for cm in get_nodes_in_group("chunk_manager"):
		if not bool(cm.get("is_dream_layer")) and not bool(cm.get("panorama_mode")) and cm.has_method("floor_y_below"):
			y = int(round(float(cm.floor_y_below(p + Vector3(0, 3.0, 0), 40))))
	return Vector3i(floori(p.x), y, floori(p.z))

func _place_torch(c: Vector3i) -> bool:
	if gs.wake_blocks.has(c): return false
	if not gs.place_wake_block(c, "torch"): return false
	gs.wake_blocks[c]["attach"] = [c.x, c.y - 1, c.z]
	var vox: Node = build._wake_voxels()
	if vox: vox.sync_cells([c])
	return true

func layout_cells(center: Vector3) -> Array:
	var n := int(_arg("layout", "3"))
	var out: Array = []
	for i in n:
		var ang := TAU * float(i) / float(n)
		out.append(_floor_cell(center + Vector3(cos(ang) * 3.0, 0, sin(ang) * 3.0)))
	return out

func _fight(diff: String, sd: int) -> Dictionary:
	seed(sd)
	gs.set_difficulty(diff)
	paused = false
	for i in 10: await process_frame
	gs.god_mode = true
	gs.heal_player_full()
	gs.anaconda_defeated = false
	for c in gs.wake_blocks.keys():
		if str(gs.wake_blocks[c].get("kind", "")) == "torch": gs.wake_blocks.erase(c)
	gs.mark_torches_dirty()
	gs.set_slot(0, {"id": "metal_sword", "name": "metal_sword", "count": 1})
	gs.select_item_slot(0); build._update_hand_tools()
	for d in get_nodes_in_group("day_cycle"): d.set_time(1025.0)   # 23:05 — начало ночи (ночь 23:00–6:00 = 415 с)
	var center: Vector3 = player.global_position
	var cells := layout_cells(center)
	for c in cells: _place_torch(c)
	var rng := RandomNumberGenerator.new(); rng.seed = sd
	var sp_ang := rng.randf() * TAU
	var wob_r := rng.randf_range(0.3, 1.4)          # игрок переминается внутри треугольника
	var wob_w := rng.randf_range(0.4, 1.2)
	var boss: Node = load("res://scripts/boss_anaconda.gd").spawn_at(main.wake_world, center + Vector3(cos(sp_ang), 0, sin(sp_ang)) * 8.0, "console")
	var t := 0.0; var swing := 0.0; var repl := 0.0; var replaced := 0; var swings := 0
	var hp_before_swings := 0; var weapon_dmg := 0
	var end := "timeout"
	var max_hp := int(boss.max_hp) if boss else 0
	var lit_t := 0.0
	while t < LIMIT:
		await physics_frame
		t += 1.0 / 60.0
		if paused:
			var vs := get_first_node_in_group("victory_screen")
			if vs and vs.has_method("close"): vs.close()
			paused = false
		if gs.anaconda_defeated: end = "killed"; break
		if not is_instance_valid(boss) or boss.is_queued_for_deletion(): end = "gone"; break
		if int(boss.state) == boss.S.LEAVING: end = "left: " + str(boss.get("leave_reason")); break
		player.global_position = Vector3(center.x + cos(t * wob_w) * wob_r, player.global_position.y, center.z + sin(t * wob_w) * wob_r)
		if boss.light_dps() > 0.0: lit_t += 1.0 / 60.0
		# меч: бьём голову, когда она рядом — урон должен быть 0
		swing -= 1.0 / 60.0
		var head: Node3D = boss.get("_head")
		if swing <= 0.0 and head and head.global_position.distance_to(player.global_position) < 3.0:
			swing = SWING
			var light_before := float(boss.light_damage_total)
			var hp0 := int(boss.hp)
			boss.take_damage(30)
			swings += 1
			weapon_dmg += maxi(0, hp0 - int(boss.hp)) - int(float(boss.light_damage_total) - light_before)
		# замена сломанных факелов
		var missing: Array = []
		for c in cells:
			if not gs.wake_blocks.has(c): missing.append(c)
		if missing.is_empty(): repl = 0.0
		else:
			repl += 1.0 / 60.0
			if repl >= 1.5:
				repl = 0.0
				if _place_torch(missing[0]): replaced += 1
	if is_instance_valid(boss) and not boss.is_queued_for_deletion(): boss.queue_free()
	for n in get_nodes_in_group("anaconda_minion"): n.queue_free()
	var vs2 := get_first_node_in_group("victory_screen")
	if vs2 and vs2.has_method("close"): vs2.close()
	paused = false
	for i in 30: await process_frame
	var res := {"diff": diff, "seed": sd, "end": end, "t": snappedf(t, 0.1), "max_hp": max_hp, "torches_replaced": replaced,
		"sword_swings": swings, "weapon_damage": weapon_dmg, "lit_share": snappedf(lit_t / maxf(t, 0.01), 0.01)}
	print("TTK row ", JSON.stringify(res))
	return res
