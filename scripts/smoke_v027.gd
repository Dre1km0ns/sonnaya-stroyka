extends RefCounted
## v0.27 смоук: галерея (дев-сид 12), коды 27001+. Зовётся из smoke_test._run.
var T: SceneTree
var fails: Array = []
var done := false
var G: Node
const GL := preload("res://scripts/gallery_layout.gd")


func _a(cond: Variant, code: int) -> void:
	if not bool(cond):
		fails.append(code)
		push_error("SMOKE ASSERT line %d" % code)


func _wait(n: int) -> void:
	for i in range(n): await T.process_frame


func run(tree: SceneTree) -> void:
	T = tree
	G = T.root.get_node("GameState")
	_a(GL.active(12, false, false) and not GL.active(12, true, false) and not GL.active(424242, false, false) and not GL.active(6767676767, false, false), 27009)
	G.begin_world("Галерея тест", "", "12", 12, false)
	_a(G.gallery and G.dev_mode and G.peaceful and G.is_dev_console_seed(), 27001)
	var scene: Node = load("res://scenes/main.tscn").instantiate(); scene.set_meta("smoke", true); T.root.add_child(scene); T.current_scene = scene; scene.switcher.show_result_ui = false
	await _wait(30)
	var g: Node = T.get_first_node_in_group("gallery_world")
	var gw: GDScript = load("res://scripts/gallery_world.gd")
	var nb: int = gw.call("block_list").size()
	var nm: int = gw.call("mob_list").size()
	var cnt: Dictionary = g.call("counts") if g else {}
	_a(g != null and int(cnt.get("mobs", 0)) == nm and int(cnt.get("bosses", 0)) >= 4 and nb >= 20 and nm >= 10, 27002)
	var cm: Node = scene.build._wake_chunks()
	var flat := true
	for x in range(-120, 121, 7):
		for z in range(-260, 121, 9):
			if int(cm.height_at(x, z)) != 0: flat = false
	var lakes := 0; var ruins := 0; var trees := 0
	for cx in range(-6, 7):
		for cz in range(-18, 7):
			var c := Vector2i(cx, cz)
			if cm.chunk_has_lake(c): lakes += 1 if c == GL.LAKE_CHUNK else 100
			if cm.chunk_has_ruin(c): ruins += 1 if c == GL.RUIN_CHUNK else 100
			trees += cm.tree_plan(c).size()
	_a(flat and lakes == 1 and ruins == 1 and trees == 1 and not cm._caves_enabled(), 27003)
	var gb := 0
	for c in G.wake_blocks:
		if G.wake_blocks[c].get("gallery", false): gb += 1
	_a(gb >= nb * 2 and G.starter_camp_built, 27004)
	# замершие боссы и мобы не бьют: стоим вплотную к каждому экспонату
	G.god_mode = false
	var hp0: int = G.player_hp
	var pl: Node3D = scene.player
	for e in g.exhibits:
		pl.global_position = (e.node as Node3D).global_position + Vector3(-1.0, 0.2, 0)
		await _wait(4)
	await _wait(30)
	_a(G.player_hp == hp0 and not G.boss_alive and T.get_nodes_in_group("boss").is_empty(), 27005)
	_a(T.get_nodes_in_group("enemy").is_empty(), 27006)
	if not is_equal_approx(G.day_time, G.GALLERY_DAY_TIME) or G.is_night(): print("SMOKE27 time ", G.day_time, " night ", G.is_night(), " dream ", G.is_dream(), " paused ", T.paused)
	_a(is_equal_approx(G.day_time, G.GALLERY_DAY_TIME) and not G.is_night(), 27007)
	var con: Node = T.get_first_node_in_group("dev_console")
	if con:
		var r: String = str(con.execute("gallery боссы"))
		var zp: Dictionary = g.get("zone_pos")
		_a(r.contains("Боссы") and pl.global_position.distance_to(zp.bosses) < 1.0 and str(con.execute("help gallery")).contains("Галерея"), 27008)
		var gv := str(con.execute("gallery вид"))
		_a(gv.contains("Прогрузка: 9") and gv.contains("ясно") and gv.contains("маленькие"), 27013)
		_a(str(con.execute("gallery время")).contains("идёт") and not G.gallery_daylock and str(con.execute("gallery время")).contains("включён"), 27010)
	scene.queue_free(); await T.process_frame; T.current_scene = null; G.reset_state()
	_a(not G.gallery, 27011)
	G.begin_world("обычный", "", "424242", 424242, false)
	_a(not G.gallery and not G.dev_mode and not G.peaceful, 27012)
	G.reset_state()
	print("SMOKE: v0.27 gallery seed 12: flat / one lake, ruin, tree / %d blocks / %d mobs / bosses frozen, no damage / always noon / console OK" % [nb, nm])
	done = true
