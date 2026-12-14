extends Node3D
## v0.19: показ испытания — фантомы (по шкале времени симуляции) и прогрызенные блоки дрейфа.
## Сон не меняется: всё это только картинка поверх. Скорость: 30 тиков симуляции в секунду.

const TPS := 30.0
const MAX_MODELS := 12        # = dream_trial.PHANTOMS
const PH_ALPHA := 0.78
const Chunky := preload("res://scripts/chunky_body.gd")
var _models: Array[Node3D] = []   # v0.27: фантомы — Chunky-модели вместо тёмных капсул (только картинка, симуляция та же)
var _br: MultiMeshInstance3D
var _core: MeshInstance3D
var _res: Dictionary = {}
var _t := 0.0
var playing := false
var shown_phantoms := 0
var shown_broken := 0
var _sfx_cd := 0.0
var _ended := false
var sounds: Array = [] # v0.20: журнал звуков показа (для смоука)
const Sfx := preload("res://scripts/sfx.gd")


func _ready() -> void:
	name = "DreamTrialView"
	add_to_group("dream_trial_view")
	for i in range(MAX_MODELS):
		var m := make_phantom()
		m.visible = false
		add_child(m)
		_models.append(m)
	_br = _mm(BoxMesh.new(), Color(1.0, 0.15, 0.1, 0.45), Color(1.0, 0.2, 0.1))
	(_br.multimesh.mesh as BoxMesh).size = Vector3.ONE * 1.06
	_core = MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.35; sm.height = 0.7
	_core.mesh = sm
	var cm := StandardMaterial3D.new(); cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; cm.albedo_color = Color(1.0, 0.9, 0.4)
	_core.material_override = cm
	_core.visible = false
	add_child(_core)
	GameState.trial_finished.connect(play)
	GameState.world_changed.connect(func(_d: bool) -> void: stop())


static func make_phantom() -> Node3D:
	## v0.27: призрачная модель фантома (полупрозрачная, с фиолетовым свечением).
	var m: Node3D = Chunky.make("phantom")
	m.name = "Phantom"
	ghostify(m)
	return m


static func ghostify(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var src: Material = mi.material_override
			if src == null and mi.mesh and mi.mesh.get_surface_count() > 0:
				src = mi.get_active_material(0)
			var mat: StandardMaterial3D = (src.duplicate() as StandardMaterial3D) if src is StandardMaterial3D else StandardMaterial3D.new()
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			var a := mat.albedo_color
			mat.albedo_color = Color(a.r, a.g, a.b, PH_ALPHA * a.a)
			if not mat.emission_enabled:
				mat.emission_enabled = true
				mat.emission = Color(0.45, 0.25, 0.75)
				mat.emission_energy_multiplier = 0.35
			mi.material_override = mat
		ghostify(c)


func shown_models() -> int:
	var n := 0
	for m in _models:
		if m.visible: n += 1
	return n


func _mm(mesh: Mesh, col: Color, emi: Color) -> MultiMeshInstance3D:
	var m := MultiMeshInstance3D.new()
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh
	m.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col; mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true; mat.emission = emi; mat.emission_energy_multiplier = 0.8
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m


func play(r: Dictionary) -> void:
	_res = r; _t = 0.0; playing = true; _ended = false; sounds = []; shown_phantoms = 0; shown_broken = 0
	_sound("trial_start", -10.0)
	_core.visible = true
	_core.position = Vector3(r.core) + Vector3(0.5, 0.6, 0.5)
	show_tick(0)


func stop() -> void:
	playing = false; _res = {}
	for m in _models: m.visible = false
	_br.multimesh.instance_count = 0; _core.visible = false
	shown_phantoms = 0; shown_broken = 0


func show_tick(tick: int) -> void:
	if _res.is_empty(): return
	var tl: Array = _res.timeline
	if tl.is_empty(): return
	var fr: Array = tl[clampi(tick, 0, tl.size() - 1)]
	var y: float = float(_res.y0)
	for i in range(_models.size()):
		var m: Node3D = _models[i]
		if i >= fr.size():
			m.visible = false
			continue
		var p: Vector2i = fr[i]
		var tgt := _phantom_spot(p, y)
		if not m.visible or m.position.distance_to(tgt) > 1.6:
			m.position = tgt
		else:
			var d := tgt - m.position
			if Vector2(d.x, d.z).length() > 0.05:
				m.rotation.y = lerp_angle(m.rotation.y, atan2(d.x, d.z), 0.35)
			m.position = m.position.lerp(tgt, 0.35)
		m.visible = true
	var cells: Array = []
	for i in range(_res.broken.size()):
		if int(_res.broken_t[i]) <= tick: cells.append(_res.broken[i])
	_br.multimesh.instance_count = cells.size()
	for i in range(cells.size()):
		_br.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(cells[i]) + Vector3(0.5, 0.5, 0.5)))
	if playing and _sfx_cd <= 0.0:
		if fr.size() < shown_phantoms: _sound("trial_burn", -16.0); _sfx_cd = 0.12
		elif cells.size() > shown_broken: _sound("trial_breach", -12.0); _sfx_cd = 0.12
	shown_phantoms = fr.size(); shown_broken = cells.size()


func _phantom_spot(p: Vector2i, y: float) -> Vector3:
	## Куда поставить модель фантома в клетке p. Блок высотой 1 (пол, порог) — стоит на нём.
	## В стене (грызёт её) — прижат снаружи к стене, а не спрятан внутри блоков.
	var B: Dictionary = GameState.dream_blocks
	var yi := int(y)
	var lo := B.has(Vector3i(p.x, yi, p.y)); var hi := B.has(Vector3i(p.x, yi + 1, p.y))
	var base := Vector3(p.x + 0.5, y, p.y + 0.5)
	if lo and not hi:
		return base + Vector3(0, 1, 0)
	if not lo and not hi:
		return base
	var core: Vector3i = _res.get("core", Vector3i(p.x, yi, p.y))
	var best := Vector2i.ZERO; var best_d := -1.0
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var q: Vector2i = p + d
		if B.has(Vector3i(q.x, yi, q.y)) or B.has(Vector3i(q.x, yi + 1, q.y)): continue
		var dd := Vector2(q.x - core.x, q.y - core.z).length()
		if dd > best_d: best_d = dd; best = d
	if best_d < 0.0:
		return base + Vector3(0, 2, 0)   # со всех сторон стена — видно сверху
	return base + Vector3(best.x, 0, best.y) * 0.8


func _process(delta: float) -> void:
	if not playing: return
	_t += delta * TPS
	_sfx_cd -= delta
	var tick := int(_t)
	show_tick(tick)
	if not _ended and tick >= _res.timeline.size():
		_ended = true
		_sound("trial_held" if bool(_res.get("held", false)) else "trial_fail", -9.0)
	if tick >= _res.timeline.size() + int(TPS * 3.0):
		stop()   # три секунды после конца — убираем


func _sound(kind: String, db: float) -> void:
	sounds.append(kind)
	Sfx.play(kind, self, db)
