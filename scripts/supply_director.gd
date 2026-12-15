extends RefCounted
## Independent supply scheduling; authored stage timelines contain combat events only.
const Catalog = preload("res://scripts/enemy_catalog.gd")
const EARLY_POWER_SECONDS: float = 1.0
const START_SECONDS: float = 10.0
const BOSS_MARGIN_SECONDS: float = 10.0
const POWER_COUNT: int = 3
const POWER_COUNTS_BY_START_LEVEL: Array[int] = [6,5,4,3,3,3,3]
const HEALTH_COUNT: int = 3
const DAMAGE_HEALTH_CHANCES: Array[float] = [0.35,0.25,0.15]
const SPAWN_X := Vector2(75,275)
var rng := RandomNumberGenerator.new()
var schedule: Array = []
var cursor: int = 0
var window_end: float = 0.0
var damage_supply_count: int = 0
var warning_health_spawned: bool = false
func _init() -> void: rng.randomize()
func plan(stage: int, starting_power: int, events: Array, boss_rush: bool = false) -> void:
	schedule.clear()
	cursor = 0
	window_end = 0
	damage_supply_count = 0
	warning_health_spawned = false
	if boss_rush: return
	for event in events:
		if event.action=="spawn" and Catalog.definition(int(event.definition_id)).get("role","")=="boss":
			window_end = float(event.at)-BOSS_MARGIN_SECONDS
			break
	var power_count: int = POWER_COUNTS_BY_START_LEVEL[clampi(starting_power,1,7)-1] if stage>=2 else POWER_COUNT
	if stage>=2:
		var early_count: int = clampi(4-starting_power,1,3)
		for i in range(early_count): schedule.append(_delivery(EARLY_POWER_SECONDS,201))
		power_count -= early_count
	if window_end<=START_SECONDS: return
	var kinds: Array = []
	for i in range(HEALTH_COUNT): kinds.append(202)
	for i in range(power_count): kinds.append(201)
	# Shuffle payload order, then choose one random time in each equal window slice.
	# This remains random while avoiding stacked or heavily clustered deliveries.
	for i in range(kinds.size()-1,0,-1):
		var j: int = rng.randi_range(0,i)
		var saved: int = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = saved
	var slice: float = (window_end-START_SECONDS)/kinds.size()
	for i in range(kinds.size()):
		schedule.append(_delivery(START_SECONDS+slice*(i+rng.randf_range(0.1,0.9)),int(kinds[i])))
func _delivery(at: float, kind: int) -> Dictionary:
	return {"at":at,"kind":kind,"pos":Vector2(rng.randf_range(SPAWN_X.x,SPAWN_X.y),480),"pattern":1074}
func advance(g: Node) -> void:
	if g.run_settings.boss_rush or g.state!="playing" or not g.boss.is_empty(): return
	while cursor<schedule.size() and float(schedule[cursor].at)<=g.stage_elapsed_seconds+0.000000003:
		var delivery: Dictionary = schedule[cursor]
		cursor += 1
		_spawn(g,delivery)
func on_boss_warning(g: Node) -> void:
	if g.run_settings.boss_rush or g.state!="playing" or g.hp<=0 or warning_health_spawned: return
	warning_health_spawned = true
	_spawn(g,_delivery(g.stage_elapsed_seconds,202))
func on_player_hit(g: Node) -> void:
	# Extra delivery: only successful rolls consume the per-stage allowance.
	# Unlike scheduled deliveries this also applies during BossRush fights.
	if g.state!="playing" or g.hp<=0: return
	var difficulty: int=g.run_settings.difficulty
	var limit: int=3 if difficulty==2 else 2
	if difficulty>1 and damage_supply_count>=limit: return
	var chance: float=DAMAGE_HEALTH_CHANCES[mini(damage_supply_count,DAMAGE_HEALTH_CHANCES.size()-1)]
	if rng.randf()>=chance: return
	damage_supply_count += 1
	_spawn(g,_delivery(g.stage_elapsed_seconds,202))
func _spawn(g: Node, delivery: Dictionary) -> void:
	g.enemies.append(Catalog.create(int(delivery.kind),delivery.pos,int(delivery.pattern)))
	g.stats.spawned += 1
	g.stats.supply_spawned += 1
