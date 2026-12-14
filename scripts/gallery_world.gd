extends Node3D
## v0.27 (t161u): галерея дев-сида 12. Ставит блоки-экспонаты (один раз, они сохраняются как обычные блоки Яви)
## и неподвижные модели мобов и боссов (каждый запуск: это только картинка — без ИИ, урона, музыки и полосы HP).
## Списки берутся из реестров игры: блоки — GameState.PLACEABLE_BLOCKS и transfer_plan.BLOCKS,
## мобы — пресеты chunky_body (кроме боссовых) и миньоны, так что новое появляется в галерее само.

const GL := preload("res://scripts/gallery_layout.gd")
const Chunky := preload("res://scripts/chunky_body.gd")
const _Vis := preload("res://scripts/enemy_visuals.gd")
const PEDESTAL := "bedrock"
const ItemDB := preload("res://scripts/item_db.gd")
const MOB_NAMES := {
	"seam": "Шовник", "seam_elite": "Шовник-тяжёлый", "ghost0": "Призрак-саван", "ghost1": "Бесёнок",
	"ghost2": "Рогатый призрак", "ghost3": "Скелет", "phantom": "Фантом испытания", "jumper": "Прыгун",
	"archer": "Стрелок", "thief": "Воришка", "lizard": "Ящерка", "clown": "Клоун-камикадзе",
	"clown_shard": "Осколок Антона", "clown_friend": "Клоун-союзник", "mother": "Мать блоков", "anton": "Антон",
}
## Миньоны не на chunky_body: [ид, скрипт, имя, режим]
const EXTRA_MOBS := [
	["blockling", "res://scripts/blockling.gd", "Блокоид", "minion"],
	["blockolith", "res://scripts/blockling.gd", "Блоколит", "blockolith"],
	["anaconda_worm", "res://scripts/anaconda_worm.gd", "Землеройка", ""],
]

var exhibits: Array = []      # [{zone, id, name, node}]
var zone_pos: Dictionary = {} # зона -> Vector3 (куда телепортировать игрока)
var built_blocks := 0


static func block_list() -> Array:
	var out: Array = []
	for id in GameState.PLACEABLE_BLOCKS:
		if not out.has(id): out.append(id)
	for id in load("res://scripts/transfer_plan.gd").BLOCKS:
		if not out.has(id) and not ItemDB.is_special(str(id)): out.append(id)
	return out


static func mob_list() -> Array:
	var out: Array = []
	for p in Chunky.PRESETS:
		if not GL.BOSS_PRESETS.has(p) and not GL.NOT_MOBS.has(p): out.append(p)
	for e in EXTRA_MOBS: out.append(e[0])
	return out


static func mob_name(id: String) -> String:
	for e in EXTRA_MOBS:
		if e[0] == id: return str(e[2])
	return str(MOB_NAMES.get(id, id.capitalize()))


func _ready() -> void:
	name = "GalleryWorld"
	add_to_group("gallery_world")
	var nb := block_list().size()
	var nm := mob_list().size()
	var bz := GL.bosses_z0(nb, nm)
	zone_pos = {
		"spawn": GL.SPAWN, "tree": Vector3(1.5, 1.0, -1.0), "water": Vector3(1.5, 1.0, -17.0), "ruin": Vector3(1.5, 1.0, -32.0),
		"blocks": Vector3(1.5, 1.0, GL.BLOCKS_Z0 + 4), "mobs": Vector3(1.5, 1.0, GL.mobs_z0(nb) + 4), "bosses": Vector3(1.5, 1.0, bz + 8),
	}
	_build_exhibits(nb, nm)
	_build_signs(nb, nm)


func place_blocks(wake_voxels: Node) -> int:
	## Один раз на новый мир (хост или одиночная игра): блоки на постаментах + факелы-вешки вдоль тропы.
	var n := 0
	var list := block_list()
	for i in range(list.size()):
		var c := GL.block_cell(i)
		if _put(Vector3i(c.x, 0, c.z), "stone" if str(list[i]) == PEDESTAL else PEDESTAL, wake_voxels): n += 1
		if _put(c, str(list[i]), wake_voxels): n += 1
	var z_end := GL.path_end(list.size(), mob_list().size())
	var z := -10
	while z >= z_end:
		if _put(Vector3i(GL.MARK_X, 0, z), "torch", wake_voxels): n += 1
		z -= 6
	if wake_voxels and wake_voxels.has_method("flush_dirty"):
		wake_voxels.flush_dirty()
	built_blocks = n
	return n


func _put(c: Vector3i, kind: String, wake_voxels: Node) -> bool:
	if GameState.wake_blocks.has(c): return false
	if not GameState.place_wake_block(c, kind): return false
	GameState.wake_blocks[c]["gallery"] = true
	if wake_voxels and wake_voxels.has_method("add_block"):
		wake_voxels.add_block(c, GameState.wake_blocks[c])
	return true


func _sign(text: String, pos: Vector3, size := 40) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.008
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.outline_size = 10
	l.modulate = Color(1, 0.96, 0.85)
	l.position = pos
	add_child(l)
	return l


func _build_signs(nb: int, nm: int) -> void:
	# v0.27: подписи зон — над зоной, подальше от тропы и не огромные (не режутся краем кадра)
	_sign("Галерея", Vector3(3.5, 8.6, -6.0), ZONE_FONT)
	_sign("Вода", Vector3(8.5, 3.0, -24.5), ZONE_FONT)
	_sign("Руины", Vector3(8.5, 8.0, -40.5), ZONE_FONT)
	_sign("Все блоки", Vector3(BLOCK_SIGN_X + 3.0, 4.0, GL.BLOCKS_Z0 - 3.0), ZONE_FONT)
	_sign("Мобы", Vector3(GL.MOB_X + 3.0, 4.0, GL.mobs_z0(nb) - 3.0), ZONE_FONT)
	_sign("Боссы", Vector3(GL.BOSS_X + 4.0, 8.0, GL.bosses_z0(nb, nm) - 4.0), ZONE_FONT)
	var list := block_list()
	for i in range(list.size()):
		var c := GL.block_cell(i)
		var h := 2.0 if str(list[i]) in ["door", "idea_catcher"] else 1.0
		_sign(ItemDB.display_name(str(list[i]), str(list[i])), Vector3(c.x + 0.5, c.y + h + 0.6, c.z + 0.5), 30)

const BLOCK_SIGN_X := 5.5
const ZONE_FONT := 44


func _add(zone: String, id: String, nm: String, node: Node3D) -> void:
	exhibits.append({"zone": zone, "id": id, "name": nm, "node": node})


func _build_exhibits(nb: int, nm: int) -> void:
	var mobs := mob_list()
	for i in range(mobs.size()):
		var id := str(mobs[i])
		var pos := GL.mob_pos(nb, i)
		var n := _make_mob(id)
		if n == null: continue
		add_child(n)
		n.global_position = pos
		n.rotation.y = -PI / 2.0     # лицом к тропе (−X)
		_freeze(n)
		_add("mobs", id, mob_name(id), n)
		var top := float(n.call("height")) if n.has_method("height") else 1.2
		_sign(mob_name(id), pos + Vector3(0, top + 0.6, 0), 30)
	var z := float(GL.bosses_z0(nb, nm))
	# Мать блоков — большой куб
	var mother := Node3D.new(); mother.name = "GalleryMother"
	add_child(mother)
	_Vis.attach_chunky(mother, "mother")
	mother.global_position = Vector3(GL.BOSS_X, 0, z)
	mother.rotation.y = -PI / 2.0
	_add("bosses", "mother", "Мать блоков", mother)
	_sign("Мать блоков", Vector3(GL.BOSS_X, 4.4, z), 40)
	# Анаконда — голова и сегменты над землёй
	z -= 18.0
	var ana := _make_anaconda()
	add_child(ana)
	ana.global_position = Vector3(GL.BOSS_X, 0, z)
	_add("bosses", "anaconda", "Анаконда", ana)
	_sign("Анаконда", Vector3(GL.BOSS_X, 4.6, z), 40)
	# Бургер Смерти — тарелка-НЛО в воздухе
	z -= 20.0
	var bg: Node3D = load("res://scripts/boss_burger.gd").new()
	bg.call("_build_saucer")
	var saucer: Node3D = bg.get_node("Saucer")
	bg.remove_child(saucer)
	for wp in saucer.get_children():
		if wp.get_script() and str(wp.get_script().resource_path).ends_with("weak_point.gd"):
			var glow := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.35; sm.height = 0.7
			glow.mesh = sm
			var m := StandardMaterial3D.new(); m.albedo_color = Color(1, 0.3, 0.2); m.emission_enabled = true; m.emission = Color(1, 0.3, 0.1); m.emission_energy_multiplier = 3.0
			glow.material_override = m; glow.position = wp.position
			saucer.remove_child(wp); wp.free()
			saucer.add_child(glow)
	saucer.scale = Vector3.ONE * float(bg.get("SAUCER_SCALE"))
	# Антон — своя модель из боссa (фазы 2–3)
	bg.call("_build_anton")
	var anton: Node3D = bg.get_node("Anton")
	bg.remove_child(anton)
	bg.free()
	var burger := Node3D.new(); burger.name = "GalleryBurger"
	add_child(burger)
	burger.add_child(saucer)
	burger.global_position = Vector3(GL.BOSS_X, 4.0, z)
	_add("bosses", "burger", "Бургер Смерти", burger)
	_sign("Бургер Смерти", Vector3(GL.BOSS_X, 8.5, z), 40)
	z -= 16.0
	var anton_root := Node3D.new(); anton_root.name = "GalleryAnton"
	add_child(anton_root)
	anton_root.add_child(anton)
	anton.visible = true
	anton_root.global_position = Vector3(GL.BOSS_X, 0, z)
	anton_root.rotation.y = -PI / 2.0
	_add("bosses", "anton", "Антон", anton_root)
	_sign("Антон", Vector3(GL.BOSS_X, 5.6, z), 40)
	# Клоуны (боссовые пресеты chunky, кроме Матери и Антона)
	z -= 9.0
	for p in GL.BOSS_PRESETS:
		if p in ["mother", "anton"] or not Chunky.PRESETS.has(p): continue
		var c: Node3D = Chunky.make(p)
		add_child(c)
		c.global_position = Vector3(GL.BOSS_X - 4, 0, z)
		c.rotation.y = -PI / 2.0
		_add("bosses", p, mob_name(p), c)
		_sign(mob_name(p), Vector3(GL.BOSS_X - 4, float(c.call("height")) + 0.6, z), 30)
		z -= 4.0


func _make_mob(id: String) -> Node3D:
	for e in EXTRA_MOBS:
		if e[0] != id: continue
		var n: Node3D = load(str(e[1])).new()
		if str(e[3]) != "" and n.has_method("configure"): n.call("configure", str(e[3]))
		return n
	if id == "phantom":
		return load("res://scripts/dream_trial_view.gd").call("make_phantom")   # как в испытании — призрачный
	return Chunky.make(id)


func _freeze(n: Node3D) -> void:
	## Миньоны — настоящие скрипты: после _ready выключаем всё, кроме картинки.
	if n.get_script() == Chunky:
		return   # chunky_body — только модель, сама дышит на месте
	n.process_mode = Node.PROCESS_MODE_DISABLED
	for g in n.get_groups(): n.remove_from_group(g)
	if n is CollisionObject3D:
		(n as CollisionObject3D).collision_layer = 0; (n as CollisionObject3D).collision_mask = 0
	var bar := n.get_node_or_null("HPBar")
	if bar: bar.queue_free()
	var segs: Variant = n.get("_segs")
	if segs is Array:
		for i in range((segs as Array).size()):
			var s := (segs as Array)[i] as Node3D
			if s: s.position = Vector3(0, 0.17, float(i) * 0.45)
	n.add_to_group("gallery_exhibit")


func _make_anaconda() -> Node3D:
	var a: Node3D = load("res://scripts/boss_anaconda.gd").new()
	a.call("_build_body")
	var root := Node3D.new(); root.name = "GalleryAnaconda"
	var kids := a.get_children()
	for c in kids:
		a.remove_child(c)
		var bar := c.get_node_or_null("HPBar")
		if bar: bar.free()
		root.add_child(c)
	a.free()
	var segs: Array = []
	for c in root.get_children():
		if str(c.name) == "Head":
			(c as Node3D).position = Vector3(0, 2.2, 0)
			(c as Node3D).rotation.y = PI / 2.0   # морда к тропе
		else:
			segs.append(c)
	for i in segs.size():
		(segs[i] as Node3D).position = Vector3((i + 1) * 0.95, 0.8 - minf(i, 4) * 0.08, sin(i * 0.45) * 1.1)
	return root


func zone_list() -> String:
	var parts: PackedStringArray = []
	for z in GL.ZONES: parts.append("%s — %s" % [z, GL.ZONE_NAMES[z]])
	return ", ".join(parts)


func counts() -> Dictionary:
	var c := {"mobs": 0, "bosses": 0}
	for e in exhibits: c[e.zone] = int(c.get(e.zone, 0)) + 1
	c["blocks"] = block_list().size()
	return c
