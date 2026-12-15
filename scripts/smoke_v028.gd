extends RefCounted
## v0.28 смоук: бой с Анакондой быстрее (урон светом ×6), коды 28001+. Зовётся из smoke_test._run.
var T: SceneTree
var fails: Array = []
var done := false


func _a(cond: Variant, code: int) -> void:
	if not bool(cond):
		fails.append(code)
		push_error("SMOKE ASSERT line %d" % code)


func run(tree: SceneTree) -> void:
	T = tree
	var G: Node = T.root.get_node("GameState")
	var AS: GDScript = load("res://scripts/boss_anaconda.gd")
	# новые значения урона светом; HP и пороги фаз не тронуты
	_a(is_equal_approx(AS.HEAD_LIGHT_DPS, 36.0) and is_equal_approx(AS.BODY_LIGHT_DPS, 9.0) and is_equal_approx(AS.STUN_MULT, 2.0), 28001)
	_a(AS.MAX_HP == 2100 and AS.P2_AT == 1386 and AS.P3_AT == 693, 28002)
	# оценка TTK при 3 факелах: Нормальный 50–75 с, Эксперт заметно дольше, но в пределах ночи (415 с)
	var tn: float = AS.estimate_ttk(float(AS.MAX_HP))
	var te: float = AS.estimate_ttk(ceilf(float(AS.MAX_HP) * float(G.EXPERT_HP)))
	_a(tn >= 50.0 and tn <= 75.0 and te > tn and te < 180.0, 28003)
	_a(float(AS.TTK_MEASURED.normal) >= 50.0 and float(AS.TTK_MEASURED.normal) <= 75.0 and float(AS.TTK_MEASURED.expert) < 180.0, 28004)
	# замер ботом (benchmarks/v028_anaconda_ttk.json), если файл есть в сборке
	if FileAccess.file_exists("res://benchmarks/v028_anaconda_ttk.json"):
		var js: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://benchmarks/v028_anaconda_ttk.json"))
		var sn: Dictionary = (js as Dictionary).get("summary", {}).get("normal", {}) if js is Dictionary else {}
		_a(int(sn.get("kills", 0)) == int(sn.get("runs", -1)) and float(sn.get("avg", 0)) >= 50.0 and float(sn.get("avg", 0)) <= 75.0, 28005)
	# оружие по-прежнему ничего не делает
	var ana: Node3D = AS.new()
	var hp0: int = ana.hp
	for i in 5: ana.take_damage(999)
	_a(ana.hp == hp0 and ana.weapon_hits_ignored == 5, 28006)
	ana.free()
	G.set_hint("", false)
	# консоль DevSeed
	var con: Node = T.get_first_node_in_group("dev_console")
	if con:
		var r := str(con.execute("anaconda ttk"))
		_a(r.contains("голова 36") and r.contains("тело 9") and r.contains("Нормальный ≈") and str(con.execute("help anaconda")).contains("Анаконда"), 28007)
	print("SMOKE: v0.28 anaconda light head %.0f body %.0f · TTK est normal %.0f s / expert %.0f s · weapon 0" % [AS.HEAD_LIGHT_DPS, AS.BODY_LIGHT_DPS, tn, te])
	done = true
