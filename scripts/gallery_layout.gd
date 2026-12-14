extends RefCounted
## v0.27 (t161u): дев-сид 12 — «Галерея». Плоская Явь без холмов, воды, деревьев, руин, пещер и реагентов,
## кроме экспонатов вдоль одной прямой: дерево перед игроком → вода → руины → все блоки → все мобы → все боссы.
## Здесь только чистая раскладка (без GameState) — её читают и генератор чанков (в потоке), и сборщик галереи.

const SEED := 12
const SPAWN := Vector3(3, 2, 2)           # игрок смотрит на −Z, прямо на дерево
const TREE_CHUNK := Vector2i(0, -1)
const TREE_LOCAL := Vector2i(3, 10)       # мир (3, −6)
const TREE_H := 5
const PATH_X := 0                         # тропа вдоль x = 0, экспонаты справа (x ≥ 4)
const MARK_X := -1                        # факелы-вешки вдоль тропы
const LAKE_CHUNK := Vector2i(0, -2)
const LAKE_RECT := Rect2i(4, 3, 10, 10)   # локальные клетки чанка: мир x 4..13, z −29..−20
const RUIN_CHUNK := Vector2i(0, -3)
const RUIN_PLAN := [{"x": 4, "z": 4, "w": 9, "d": 8, "h": 6, "shape": 0}]   # башня-руина, мир x 4..12, z −44..−37
const BLOCKS_Z0 := -54
const BLOCK_STEP := 3
const BLOCK_X := 5
const MOB_GAP := 8
const MOB_STEP := 4
const MOB_X := 6
const BOSS_GAP := 12
const BOSS_X := 12
## Пресеты Chunky, которые относятся к боссам (стоят в зоне боссов) или не мобы вовсе.
const BOSS_PRESETS := ["mother", "anton", "clown", "clown_shard", "clown_friend"]
const NOT_MOBS := ["player"]
const VIEW_RADIUS := 9                    # галерея прогружает 9 чанков (плоские — дёшево), туман у самого края
const ZONES := ["spawn", "tree", "water", "ruin", "blocks", "mobs", "bosses"]
const ZONE_NAMES := {"spawn": "Старт", "tree": "Дерево", "water": "Вода", "ruin": "Руины", "blocks": "Все блоки", "mobs": "Мобы", "bosses": "Боссы"}


static func active(seed_value: int, dream: bool, panorama: bool) -> bool:
	return seed_value == SEED and not dream and not panorama


static func lake_cells(coord: Vector2i) -> Dictionary:
	var out := {}
	if coord != LAKE_CHUNK:
		return out
	for lx in range(LAKE_RECT.position.x, LAKE_RECT.end.x):
		for lz in range(LAKE_RECT.position.y, LAKE_RECT.end.y):
			out[Vector2i(lx, lz)] = true
	return out


static func tree_plan(coord: Vector2i) -> Array:
	if coord != TREE_CHUNK:
		return []
	return [{"base": TREE_LOCAL, "h": TREE_H, "salt": 0}]


static func ruin_plan(coord: Vector2i) -> Array:
	return RUIN_PLAN.duplicate(true) if coord == RUIN_CHUNK else []


static func block_cell(i: int) -> Vector3i:
	## Клетка экспоната-блока (на постаменте y = 0, сам блок y = 1).
	return Vector3i(BLOCK_X, 1, BLOCKS_Z0 - i * BLOCK_STEP)


static func mobs_z0(block_count: int) -> int:
	return BLOCKS_Z0 - (block_count - 1) * BLOCK_STEP - MOB_GAP


static func mob_pos(block_count: int, i: int) -> Vector3:
	return Vector3(MOB_X + 0.5, 0.0, mobs_z0(block_count) - i * MOB_STEP + 0.5)


static func bosses_z0(block_count: int, mob_count: int) -> int:
	return mobs_z0(block_count) - (mob_count - 1) * MOB_STEP - BOSS_GAP


static func path_end(block_count: int, mob_count: int) -> int:
	return bosses_z0(block_count, mob_count) - 80
