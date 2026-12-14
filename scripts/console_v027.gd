extends RefCounted
## v0.27: команды DevSeed для правок v0.27 (меню, HUD, цель, подсказки Сна, фантомы, сеть).
const V24 := preload("res://scripts/console_v024.gd")
const Obj := preload("res://scripts/objectives.gd")

const HELP := {
	"menufit": "Проверка главного меню: помещаются ли все 7 кнопок (до «Выход») в окно 1280×720 — любое 16:9 масштабируется из него. Пример: menufit",
	"hudcheck": "Проверка HUD: какие видимые элементы налезают друг на друга (DEV-СИД, осознанность, карта, панель целей, полоса босса). Пусто — всё чисто. Пример: hudcheck",
	"goal": "Текущая цель на панели целей и следующий ★-этап. Пример: goal",
	"hintcheck": "Подсказки Сна в чате: сколько строк сейчас висит. После пробуждения должно быть 0. «hintcheck тест» — добавить тестовую подсказку (во Сне). Пример: hintcheck",
	"phantom": "Фантом испытания: «phantom» — поставить модель фантома в 3 м перед тобой, «phantom убрать» — убрать, «phantom статус» — сколько фантомов показано в испытании. Пример: phantom",
	"gallery": "Галерея (дев-сид 12): без слова — список зон и сколько экспонатов; «gallery <зона>» — перенестись к зоне: старт, дерево, вода, руины, блоки, мобы, боссы; «gallery время» — включить или выключить вечный полдень; «gallery доставить» — поставить недостающие блоки-экспонаты; «gallery вид» — проверить дальность видимости, туман, погоду и размер подписей зон. Пример: gallery боссы",
	"netfix": "Проверка исправлений сети v0.27: выбор оси «вверх» для сегментов Анаконды у клиента (без предупреждения colinear). Пример: netfix",
}

const COMPLETIONS := ["menufit", "hudcheck", "goal", "hintcheck", "phantom", "netfix", "gallery"]
const ZONE_ALIASES := {"старт": "spawn", "спавн": "spawn", "дерево": "tree", "вода": "water", "руины": "ruin", "руина": "ruin",
	"блоки": "blocks", "мобы": "mobs", "боссы": "bosses"}


static func register() -> void:
	for k in HELP:
		V24.extra_help[k] = HELP[k]
		V24.handlers[k] = func(c: Node, aa: PackedStringArray) -> String: return run(c, aa)
	for c in COMPLETIONS:
		if not V24.extra_completions.has(c):
			V24.extra_completions.append(c)


static func run(c: Node, a: PackedStringArray) -> String:
	var cmd := a[0]
	var arg := a[1].to_lower() if a.size() > 1 else ""
	match cmd:
		"menufit":
			var h := int(load("res://scripts/main_menu.gd").call("menu_layout_height"))
			return "Меню: %d кнопок, высота столбца %d из 720 — %s." % [7, h, "влезает" if h <= 720 else "НЕ влезает"]
		"hudcheck":
			var hud := c.get_tree().get_first_node_in_group("hud")
			if hud == null or not hud.has_method("overlap_report"):
				return "HUD не найден."
			var bad: Array = hud.call("overlap_report")
			return ("Наложений нет (%s)." % ("Сон" if GameState.is_dream() else "Явь")) if bad.is_empty() else "Наложения: " + ", ".join(PackedStringArray(bad))
		"goal":
			var cur: Dictionary = Obj.current(GameState)
			var big: Dictionary = Obj.next_big(GameState)
			return "Цель: %s (%s). Дальше: %s." % [str(cur.get("title", "—")), str(cur.get("id", "")), str(big.get("title", "—")) if not big.is_empty() else "—"]
		"hintcheck":
			if arg in ["тест", "test"]:
				if not GameState.is_dream():
					return "Тестовая подсказка ставится только во Сне."
				GameState.set_hint("Выбран Клин. Q — материализовать (тест)")
				return "Тестовая подсказка добавлена. Проснись (F) и повтори hintcheck."
			var hud := c.get_tree().get_first_node_in_group("hud")
			var in_chat := 0
			if hud and hud.has_method("chat_lines"):
				for line in hud.call("chat_lines"):
					if GameState.dream_hint_lines.has(str(line)) or str(line).begins_with("Выбран "):
						in_chat += 1
			return "Подсказок Сна в чате: %d (в памяти %d). Мир: %s." % [in_chat, GameState.dream_hint_lines.size(), "Сон" if GameState.is_dream() else "Явь"]
		"phantom":
			var p := c.get_tree().get_first_node_in_group("player") as Node3D
			var old := c.get_tree().get_first_node_in_group("phantom_preview")
			if arg in ["убрать", "clear"]:
				if old: old.queue_free()
				return "Фантом убран." if old else "Фантома нет."
			if arg in ["статус", "status"]:
				var v := c.get_tree().get_first_node_in_group("dream_trial_view")
				if v == null: return "Показ испытания не найден."
				return "Испытание: %s, фантомов в кадре %d, моделей видно %d." % ["идёт" if v.playing else "нет", int(v.shown_phantoms), int(v.call("shown_models"))]
			if p == null:
				return "Игрок не найден."
			if old: old.queue_free()
			var m: Node3D = load("res://scripts/dream_trial_view.gd").call("make_phantom")
			m.add_to_group("phantom_preview")
			c.get_tree().current_scene.add_child(m)
			var fwd := -p.global_transform.basis.z; fwd.y = 0
			fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
			m.global_position = p.global_position + fwd * 3.0
			m.rotation.y = atan2(-fwd.x, -fwd.z)
			return "Фантом поставлен в 3 м перед тобой. «phantom убрать» — убрать."
		"gallery":
			var g := c.get_tree().get_first_node_in_group("gallery_world")
			if g == null or not GameState.gallery:
				return "Галерея есть только в мире с сидом 12. Создай мир и введи сид 12."
			if arg == "":
				var cnt: Dictionary = g.call("counts")
				return "Галерея: блоков %d, мобов %d, боссов и клоунов %d. Время: %s. Зоны: %s." % [int(cnt.blocks), int(cnt.mobs), int(cnt.bosses), "вечный полдень" if GameState.gallery_daylock else "идёт", str(g.call("zone_list"))]
			if arg in ["время", "time"]:
				GameState.gallery_daylock = not GameState.gallery_daylock
				return "Вечный полдень включён." if GameState.gallery_daylock else "Время снова идёт. Ночные мобы всё равно не придут."
			if arg in ["вид", "view", "туман"]:
				var gsx := c.get_node("/root/GameSettings")
				var cmx := c.get_tree().current_scene.get("wake_chunks") as Node
				var rad := int(cmx.get("load_radius")) if cmx else -1
				var fe := float(gsx.call("fog_end_distance"))
				var small := true
				for s in g.find_children("*", "Label3D", true, false):
					if (s as Label3D).font_size > 48: small = false
				return "Прогрузка: %d чанков. Туман начинается с %d м, полностью — %d м. Погода: %s. Подписи зон: %s." % [rad, int(fe * 0.8), int(fe), str({"clear": "ясно", "rain": "дождь", "fog": "туман"}.get(GameState.weather, GameState.weather)), "маленькие" if small else "БОЛЬШИЕ"]
			if arg in ["доставить", "rebuild"]:
				var n := int(g.call("place_blocks", c.get_tree().current_scene.get("wake_voxels")))
				return "Доставлено блоков: %d." % n
			var zone := str(ZONE_ALIASES.get(arg, arg))
			var zp: Dictionary = g.get("zone_pos")
			if not zp.has(zone):
				return "Нет зоны «%s». Зоны: %s." % [arg, str(g.call("zone_list"))]
			if GameState.is_dream():
				return "Галерея в Яви. Проснись и повтори."
			var p := c.get_tree().get_first_node_in_group("player") as Node3D
			if p == null: return "Игрок не найден."
			p.global_position = zp[zone]
			if "velocity" in p: p.set("velocity", Vector3.ZERO)
			p.rotation.y = 0.0
			return "Ты у зоны «%s». Иди вперёд по тропе." % str(load("res://scripts/gallery_layout.gd").ZONE_NAMES[zone])
		"netfix":
			var up_v: Vector3 = load("res://scripts/net_proxy.gd").call("up_for", Vector3(0, -1, 0.01))
			var up_h: Vector3 = load("res://scripts/net_proxy.gd").call("up_for", Vector3(1, 0.1, 0))
			return "Вертикальный сегмент: ось %s, горизонтальный: %s — %s." % [str(up_v), str(up_h), "исправно" if up_v == Vector3.RIGHT and up_h == Vector3.UP else "ОШИБКА"]
	return ""
