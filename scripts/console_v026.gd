extends RefCounted
## v0.26: команды DevSeed для сетевых фич. Регистрируются в console_v024 из dev_console._ready.
const V24 := preload("res://scripts/console_v024.gd")
const CU := preload("res://scripts/combat_util.gd")

const HELP := {
	"netproto": "Версия сетевого протокола v0.26: хост и клиент должны совпадать, иначе вход отклоняется. Пример: netproto",
	"netchunks": "Прогрузка Яви вокруг всех игроков: сколько дальних центров (клиентов в Яви) держит хост и сколько чанков загружено. Пример: netchunks",
	"bosstarget": "Текущая цель живых боссов (Мать, Анаконда, Бургер) — ближайший живой игрок в Яви, в сети в том числе клиент. Пример: bosstarget",
	"killreward": "Кто получил последнюю награду за убийство: хост (last_reward_host=да) или клиент. В сети осыпь за обычного моба идёт тому, кто добил; за босса — всем, кто бил. Пример: killreward",
	"avrevive": "Снять позу смерти у всех сетевых аватаров и, если ты мёртв, вернуть HP. Проверка, что модель после смерти снова видна. Пример: avrevive",
	"bosshurt": "Тест: живой босс наносит 8 урона всем игрокам в Яви (как удар в сети, в том числе клиентам). Пример: bosshurt",
}

const COMPLETIONS := ["netproto", "netchunks", "bosstarget", "killreward", "avrevive", "bosshurt"]


static func register() -> void:
	for k in HELP:
		V24.extra_help[k] = HELP[k]
		V24.handlers[k] = func(c: Node, aa: PackedStringArray) -> String: return run(c, aa)
	for c in COMPLETIONS:
		if not V24.extra_completions.has(c):
			V24.extra_completions.append(c)


static func run(c: Node, a: PackedStringArray) -> String:
	var cmd := a[0]
	match cmd:
		"netproto":
			return "Протокол сети: v%s. Таймаут ENet — обычный (не укороченный)." % str(NetSession.PROTO)
		"netchunks":
			var cm: Node = null
			for n in c.get_tree().get_nodes_in_group("chunk_manager"):
				if not bool(n.get("is_dream_layer")) and not bool(n.get("panorama_mode")):
					cm = n
			if cm == null:
				return "Чанки Яви ещё не готовы."
			var loaded: int = (cm.get("_loaded") as Dictionary).size() if cm.get("_loaded") else 0
			var rem := int(cm.remote_center_count()) if cm.has_method("remote_center_count") else 0
			var pos: Array = NetSession.remote_wake_positions() if NetSession.is_host() else []
			return "Дальних центров: %d. Чанков Яви загружено: %d. Клиентов в Яви: %d%s." % [rem, loaded, pos.size(), "" if not NetSession.is_client() else " (смотри на хосте)"]
		"bosstarget":
			var lines: PackedStringArray = []
			for b in c.get_tree().get_nodes_in_group("boss"):
				if not is_instance_valid(b):
					continue
				var tgt: Node3D = b.call("_player") if b.has_method("_player") else CU.nearest_player(c.get_tree(), (b as Node3D).global_position)
				var nm := str(b.name)
				if b.is_in_group("block_mother"):
					nm = "Мать блоков"
				elif b.is_in_group("anaconda"):
					nm = "Анаконда"
				var who := "нет (все мертвы или во Сне)"
				if tgt != null:
					who = "%s на %s" % ["ты" if CU.is_local(tgt) else "клиент", str(tgt.global_position).pad_decimals(1)]
				lines.append("%s: %s" % [nm, who])
			return "\n".join(lines) if not lines.is_empty() else "Живых боссов нет. Призови Мать, Анаконду или Бургера и повтори."
		"killreward":
			return "Последняя награда досталась %s." % ("хосту" if GameState.last_reward_host else "клиенту")
		"avrevive":
			var n := 0
			for av in c.get_tree().get_nodes_in_group("remote_player"):
				var m: Node = av.get("_model") if av else null
				if m and m.has_method("revive"):
					m.call("revive"); av.set("dead", false); n += 1
			if GameState.player_hp <= 0:
				GameState.player_hp = GameState.PLAYER_MAX_HP
				GameState.player_hp_changed.emit(GameState.player_hp, GameState.PLAYER_MAX_HP)
			return "Аватаров восстановлено: %d." % n
		"bosshurt":
			var bosses: Array = c.get_tree().get_nodes_in_group("boss")
			if bosses.is_empty():
				return "Живого босса нет."
			var origin: Vector3 = (bosses[0] as Node3D).global_position
			var hit := 0
			for p in CU.players(c.get_tree()):
				if CU.hurt(p, 8, "тест: удар босса", origin) > 0:
					hit += 1
			return "Ударили игроков: %d." % hit
		_:
			return "Неизвестная команда."
	return ""
