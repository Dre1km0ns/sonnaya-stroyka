extends RefCounted
## v0.28: команды DevSeed для правок v0.28 (бой с Анакондой быстрее — урон светом ×6).
const V24 := preload("res://scripts/console_v024.gd")

const HELP := {
	"anaconda": "Анаконда v0.28: урон светом и сколько длится бой. «anaconda ttk» (или без слова) — урон светом по голове и телу, оценка времени боя при 3 факелах на Нормальном и Эксперте и замер ботом; если Анаконда жива — её HP и урон светом прямо сейчас. Пример: anaconda ttk",
}

const COMPLETIONS := ["anaconda"]


static func register() -> void:
	for k in HELP:
		V24.extra_help[k] = HELP[k]
		V24.handlers[k] = func(c: Node, aa: PackedStringArray) -> String: return run(c, aa)
	for c in COMPLETIONS:
		if not V24.extra_completions.has(c):
			V24.extra_completions.append(c)


static func run(c: Node, a: PackedStringArray) -> String:
	var arg := a[1].to_lower() if a.size() > 1 else "ttk"
	if arg not in ["ttk", "время", "урон"]:
		return "Ошибка: anaconda ttk"
	var AS: GDScript = load("res://scripts/boss_anaconda.gd")
	var base := float(AS.MAX_HP)
	var exp_k := float(GameState.EXPERT_HP)
	var lines: Array = []
	lines.append("Урон светом: голова %.0f в секунду за каждую зону света (до 2 зон), тело %.0f за сегмент в свете (до 4). Меч, стрелы и кирка — 0." % [AS.HEAD_LIGHT_DPS, AS.BODY_LIGHT_DPS])
	lines.append("Оценка боя при 3 факелах: Нормальный ≈ %.0f с (HP %d), Эксперт ≈ %.0f с (HP %d). Замер ботом: %.0f с и %.0f с." % [
		AS.estimate_ttk(base), int(base), AS.estimate_ttk(ceilf(base * exp_k)), int(ceilf(base * exp_k)), AS.TTK_MEASURED.normal, AS.TTK_MEASURED.expert])
	var ana := c.get_tree().get_first_node_in_group("anaconda")
	if ana and is_instance_valid(ana):
		var hp := int(ana.get("hp"))
		lines.append("Сейчас: HP %d из %d, фаза %d, урон светом %.1f в секунду, осталось примерно %.0f с." % [hp, int(ana.get("max_hp")), int(ana.get("phase")), float(ana.call("light_dps")), AS.estimate_ttk(float(hp)) - (0.0 if int(ana.get("phase")) < 3 else AS.TTK_TRANSITIONS)])
	return "\n".join(lines)
