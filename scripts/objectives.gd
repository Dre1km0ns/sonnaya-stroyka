extends RefCounted
## v0.11: цепочка целей/вех. Состояние — в GameState.milestones (сохраняется).
## Показывается только текущая рекомендация + ближайшая крупная веха.

const LIST := [
	{"id":"reagents","title":"Собери реагенты у лагеря","how":"Светящиеся кристаллы и травы вокруг разрушенного лагеря. Подойди — автоподбор. Они нужны для крафта во Сне.","stage":0},
	{"id":"first_dream","title":"Ляг на кровать и усни","how":"Кровать — в центре лагеря. E — уснуть. Во Сне ты можешь построить то, что пока невозможно в Яви.","stage":0},
	{"id":"dream_build","title":"Построй во Сне 5+ блоков","how":"ПКМ — бесплатный дрейф-блок. В инвентаре Сна лежит Верстак: выбери его в хотбаре и поставь рядом.","stage":0,"dream":true},
	{"id":"first_anchor","title":"Закрепи постройку якорем","how":"Наведись на постройку и нажми Q. R меняет якорь: гвоздь — 1 блок, клин — зона 5×5×5. Закреплённое появится в Яви копией, оригинал останется во Сне.","stage":0,"dream":true},
	{"id":"first_transfer","title":"Проснись и найди постройку в Яви","how":"F — проснуться. Копия появится в Яви на тех же координатах. Сон помнит всё построенное — вернёшься и продолжишь.","stage":0,"big":true},
	{"id":"imprint","title":"Добудь отпечаток материала","how":"Добудь в Яви бревно, землю или камень. С первого же блока материал навсегда появится в палитре Сна, T — там он бесконечен.","stage":0},
	{"id":"palette_copy","title":"Материализуй постройку из настоящего материала","how":"Во Сне построй из отпечатка — палитра на T, закрепи и проснись. Копия стоит 1 материал Яви за блок, зато не мутирует. Сломанное в Яви чинится повторным якорем во Сне.","stage":1,"dream":true},
	{"id":"dream_tools","title":"Спроектируй инструментами сновидца","how":"Во Сне: K — угол рамки, K — второй угол, L — залить материалом, Shift+L — очистить. X — зеркало, Z/U — отмена и возврат. B — рамку в чертёж, P — вставить, O — повернуть.","stage":1,"dream":true},
	{"id":"dream_request","title":"Исполни просьбу Сна","how":"Сон просит материал — он виден на панели целей. Добудь его в Яви, усни и нажми J: осознанность +15, каждые 3 просьбы — +1 слот Архива Снов.","stage":1},
	{"id":"workbench","title":"Верстак в Яви","how":"Перенеси верстак из Сна: поставь его во Сне и закрепи. E у верстака — кирка, меч, факелы.","stage":1},
	{"id":"pickaxe","title":"Скрафти кирку","how":"Верстак: 2 реагент1 + 1 реагент2. Кирка добывает камень; без неё камень не выпадает.","stage":1},
	{"id":"torch","title":"Сделай факелы","how":"Добудь бревно: удерживай ЛКМ на дереве, можно рукой или с блоком в руке. Верстак: 1 бревно + 1 реагент1 = 4 факела. Ночью свет спасает.","stage":1},
	{"id":"sawmill","title":"Лесопилка в Яви","how":"Во Сне C → Лесопилка: 4 р1 + 3 р2 + 2 р3. Поставь, закрепи, проснись. На ней — доски, сундук, дверь.","stage":1},
	{"id":"chest","title":"Поставь сундук","how":"Лесопилка: 6 досок → Сундук на 27 ячеек. Хранилище Яви и Сна — раздельное; заякоренный сундук переносит содержимое.","stage":1},
	{"id":"shelter","title":"Убежище: 30+ блоков и дверь или кровать","how":"Спроектируй дом во Сне — там полёт и бесплатная палитра — и материализуй его. Нужны стены, дверь или своя кровать.","stage":1,"big":true},
	{"id":"trial","title":"Испытай постройку фантомами","how":"Во Сне обведи дом рамкой — K, K — и нажми M. Фантомы ищут щели, перешагивают стены в 1 блок и грызут дрейф; свет их сжигает. Выдержала — материализуй её: +10…+20 осознанности.","stage":2},
	{"id":"cave_prep","title":"Подготовься к глубине: Кирка2 и 8 факелов","how":"Во Сне — Станок: 5 р3 + 2 р2 + 20 осыпи. На станке: Кирка2 = кирка + 6 камня + 1 р2. Меч2 — тоже там.","stage":2},
	{"id":"mother_signs","title":"Спустись ниже y −6 — найди следы Матери","how":"Копай под землёй. Каждый разрушенный блок — шанс 1%, что Мать блоков услышит: сначала крик-предвестие, затем она выходит.","stage":3},
	{"id":"mother","title":"Победи Мать блоков","how":"Уворачивайся от прыжка и волны, бей мечом, пока она оглушена после приземления — урон ×1,5. Блоклингов убивай. H — автолечение. Награда: Сердце структуры, алхимия, Ловец идей, Архив Снов на 8 чертежей и Каменный сад во Сне — руины, подпорки, глубинный камень в палитре.","stage":3,"big":true},
	{"id":"alchemy","title":"Алхимический стол → Хилка2","how":"Во Сне C → Алхимический стол: 4 р2 + 4 р3 + 40 осыпи. Хилка2 = хилка1 + 2 р3, лечит 40.","stage":3},
	{"id":"nest","title":"Найди гнездо Анаконды","how":"Гнёзда — тёмные круги с яйцом в дальних землях. Анаконда приходит ночью. Меч и стрелы её не берут — её жжёт свет: факел в руке и поставленные факелы рядом. Оглушения светом нет, а от четырёх и больше факелов рядом она злится и ломает их.","stage":4},
	{"id":"anaconda","title":"Победи Анаконду светом","how":"Её жжёт только свет факелов: ставь их вокруг. Больше трёх факелов рядом её злят — она выныривает под ними и ломает, держи запасные. Награда: чешуя → Меч3, броня, Сердце света и Сад света во Сне — светоблоки, светильники, факелы в палитре.","stage":4,"big":true},
	{"id":"catcher","title":"Ловец идей: больше осознанности","how":"Ловец из крафта Сна ставь рядом с кроватью в Яви. Положи 50+ блоков одного типа — запас осознанности Сна вырастет навсегда, до +51. Её тратят якоря и большие операции инструментов.","stage":5},
	{"id":"archive","title":"Сохрани чертёж в Архиве Снов","how":"Во Сне K+K — рамка, B — сохранить её в чертёж: 3 слота, после Матери — 8. N — выбрать, O — повернуть, P — вставить у прицела копией из отпечатков.","stage":5},
]

const FINAL := {"id":"","title":"Свободная стройка","how":"Все вехи пройдены. Строй невозможное во Сне — и доказывай, что способен этим воспользоваться в Яви.","stage":5}


static func title(id: String) -> String:
	for o in LIST:
		if o.id == id: return o.title
	return ""


static func index_of(id: String) -> int:
	for i in range(LIST.size()):
		if LIST[i].id == id: return i
	return -1


static func current(gs: Node) -> Dictionary:
	## Первая невыполненная цель ПОСЛЕ самой поздней выполненной: если игрок перескочил шаг
	## (например, лёг спать без реагентов), панель не застревает на пройденном этапе. Большие ★-этапы
	## (первый перенос, убежище, Мать, Анаконда) не пропускаются никогда.
	var last := -1
	for i in range(LIST.size()):
		if gs.milestones.has(LIST[i].id): last = i
	var block_start := 0
	for i in range(0, last):
		if LIST[i].get("big", false):
			if not gs.milestones.has(LIST[i].id):
				# ★-этапы не пропускаем. v0.27: но показываем первый невыполненный шаг ЭТОГО блока,
				# а не сам ★-этап: без якоря «Проснись и найди постройку» висела бы как устаревшая цель.
				for j in range(block_start, i):
					if not gs.milestones.has(LIST[j].id) and _step_open(gs, LIST[j]): return LIST[j]
				return LIST[i]
			block_start = i + 1
	for i in range(last + 1, LIST.size()):
		if not gs.milestones.has(LIST[i].id): return LIST[i]
	for o in LIST:
		if not gs.milestones.has(o.id): return o
	return FINAL


static func _step_open(gs: Node, o: Dictionary) -> bool:
	## v0.27: шаги блока до ★, которые уже не имеют смысла показывать.
	match str(o.id):
		"reagents": return gs.dream_exit_count <= 0 and not gs.milestones.has("first_dream")
		"first_dream": return gs.dream_exit_count <= 0 and not gs.is_dream()
	return true


static func next_big(gs: Node) -> Dictionary:
	var cur := current(gs)
	var start := index_of(str(cur.get("id","")))
	if start < 0: return {}
	for i in range(start + 1, LIST.size()):
		if LIST[i].get("big", false) and not gs.milestones.has(LIST[i].id): return LIST[i]
	return {}


static func done_count(gs: Node) -> int:
	var n := 0
	for o in LIST:
		if gs.milestones.has(o.id): n += 1
	return n


static func check_all(gs: Node) -> Array:
	## Условия, которые можно проверить по состоянию (вехи-события ставятся напрямую в GameState).
	var out: Array = []
	var m: Dictionary = gs.milestones
	var want := func(id: String, cond: bool) -> void:
		if cond and not m.has(id): out.append(id)
	want.call("reagents", gs.collected_reagent_ids.size() >= 2 or gs.dream_exit_count > 0)
	want.call("dream_build", gs.is_dream() and gs._dream_session_blocks >= 5)
	want.call("first_transfer", gs._transfers_done > 0)
	want.call("workbench", gs.wake_kind_count("workbench") > 0)
	want.call("pickaxe", gs.wake_has_item("pickaxe") + gs.wake_has_item("pickaxe2") > 0)
	want.call("torch", gs.wake_has_item("torch") > 0 or gs.wake_kind_count("torch") > 0)
	want.call("sawmill", gs.wake_kind_count("sawmill") > 0)
	want.call("chest", gs.wake_kind_count("chest") > 0)
	want.call("shelter", gs.wake_build_count() >= 30 and (gs.wake_kind_count("door") > 0 or gs.wake_kind_count("bed") > 0))
	want.call("cave_prep", gs.wake_has_item("pickaxe2") > 0 and gs.wake_has_item("torch") + gs.wake_kind_count("torch") >= 8)
	want.call("mother_signs", gs.deep_threat >= gs.DEEP_THREAT_WARN1 or gs.mother_defeated)
	want.call("mother", gs.mother_defeated)
	want.call("alchemy", gs.wake_kind_count("alchemy") > 0)
	want.call("nest", gs.nest_found or gs.anaconda_defeated)
	want.call("anaconda", gs.anaconda_defeated)
	want.call("catcher", gs.dream_bonus_seconds > 0.0)
	want.call("archive", not gs.blueprints.is_empty())
	want.call("dream_tools", gs.milestones.has("dream_tools"))
	want.call("dream_request", gs.requests_done > 0)
	want.call("trial", gs.milestones.has("trial"))
	return out
