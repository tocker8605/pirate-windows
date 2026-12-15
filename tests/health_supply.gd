extends SceneTree
const Game = preload("res://scripts/game.gd")
const Catalog = preload("res://scripts/enemy_catalog.gd")
const Rules = preload("res://scripts/enemy_rules.gd")
const Combat = preload("res://scripts/combat.gd")
const Clock = preload("res://scripts/timing.gd")
const Director = preload("res://scripts/supply_director.gd")
const Timeline = preload("res://scripts/stage_events.gd")
const Rng = preload("res://scripts/random.gd")
var checks := 0
var failures := 0
func check(ok: bool,message: String) -> void:
	checks += 1
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error("FAIL: "+message)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	for kind in [19,20]:
		for difficulty in range(1,6):
			check(Rules.score(kind,difficulty)==100,"supply%d release score remains100 at difficulty%d"%[kind,difficulty])
	for id in [21,41,42]:
		for rush in [false,true]: check(Rules.drop(Catalog.create(id,Vector2.ZERO),rush).is_empty(),"enemy%d no HP drop in rush%s"%[id,rush])
	for id in [20,202]:
		var e: Dictionary = Catalog.create(id,Vector2(100,300))
		check(Rules.cargo_item(e)==2 and Rules.cargo_position(e)==Vector2(125,340),"health supply%d shares mounted/released HP payload anchor"%id)
		check(not Combat.touches_player(Vector2(100,300),e),"health supply%d remains exempt from contact damage"%id)
	var protected: Dictionary = Catalog.create(202,Vector2(100,300))
	check(not Combat.shot_hits(protected.pos,protected) and not Combat.beam_hits(Vector2(100,400),protected),"approaching HP carrier is protected from bullets and beam")
	Rules.carrier(protected,292)
	check(protected.kind==202,"HP carrier stays protected before291crossing")
	protected.pos.y = 290
	Rules.carrier(protected,292)
	check(protected.kind==20 and Combat.shot_hits(protected.pos,protected),"crossing291opens HP carrier to normal fire")
	for stage in range(1,6):
		var events: Array = Timeline.load_stage(stage)
		check(events.all(func(e): return int(e.get("definition_id",0)) not in [19,20,201,202]),"stage%d timeline contains no supply carrier"%stage)
		var boss_time := 0.0
		for event in events:
			if event.action=="spawn" and Catalog.definition(int(event.definition_id)).role=="boss": boss_time = event.at; break
		for power in range(1,8):
			var director = Director.new()
			director.rng.seed = 32000+stage*10+power
			var before: int = Rng.state
			director.plan(stage,power,events)
			var expected_power: int = ([6,5,4,3,3,3,3][power-1] if stage>=2 else 3)
			check(director.schedule.filter(func(e): return e.kind==201).size()==expected_power and director.schedule.filter(func(e): return e.kind==202).size()==3,"stage%d startingPower%d gives%d power and3HP deliveries"%[stage,power,expected_power])
			check(director.schedule.all(func(e): return ((e.at>10 and e.at<boss_time-10) or (stage>=2 and e.kind==201 and e.at==1.0)) and e.pos.x>=75 and e.pos.x<=275 and e.pos.y==480 and e.pattern==1074),"stage%d supplies obey requested time/X bounds and existing approach motion"%stage)
			var early: Array = director.schedule.filter(func(e): return e.at<10)
			var expected_early: int = ([3,2,1,0,0,0,0][power-1] if stage>=2 else 0)
			check(early.size()==expected_early and early.all(func(e): return e.kind==201 and e.at==1.0),"stage%d startingPower%d has exactly the requested1second power allocation within total budget"%[stage,power])
			var ordered := true
			for i in range(1,director.schedule.size()): ordered = ordered and director.schedule[i-1].at<=director.schedule[i].at
			check(ordered and Rng.state==before,"schedule is ordered and never consumes enemy-pattern RNG")
		var first = Director.new()
		var second = Director.new()
		first.rng.seed = 100
		second.rng.seed = 101
		first.plan(stage,1,events)
		second.plan(stage,1,events)
		check(first.schedule!=second.schedule,"stage%d seed changes actual random times and X positions"%stage)
		first.plan(stage,1,events,true)
		check(first.schedule.is_empty(),"rush stage%d never schedules a carrier even with an otherwise valid time window"%stage)
	for id in [101,102,111,112,113,121,122,123,124,131,132,133]:
		var actor: Dictionary = Catalog.create(id,Vector2(100,100))
		check(Rules.drop(actor,false).is_empty() and Rules.drop(actor,true).kind==1,"boss part%d retains its intentional BossRush-only power drop"%id)
	for id in [19,20,201,202]:
		var timeline: Dictionary = {"schema_version":2,"time_unit":"seconds","events":[{"at":10,"action":"spawn","definition_id":id,"position":[150,480],"pattern":1074}]}
		check(not Timeline.validate_document(timeline).is_empty(),"timeline schema rejects supply carrier%d"%id)
	var g = Game.new()
	g.automatic = false
	g.mute = true
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g._load_stage(2)
	g.events = []
	for i in range(59): g._tick(Vector2.ZERO,false,false,false,Clock.FIXED_STEP_SECONDS)
	check(g.stats.supply_spawned==0,"early carrier cannot appear before1second")
	g._tick(Vector2.ZERO,false,false,false,Clock.FIXED_STEP_SECONDS)
	check(g.stats.supply_spawned==3 and g.enemies.size()==3 and g.enemies.all(func(e): return e.kind==201),"60th native tick creates three guaranteed power carriers at1second when starting at power1")
	for i in range(120): g._tick(Vector2.ZERO,false,false,false,Clock.FIXED_STEP_SECONDS)
	check(g.stats.supply_spawned==3,"guaranteed carrier trio is not duplicated on following ticks")
	g._load_stage(1)
	g.events = []
	g.supply_director.schedule = [{"at":10.1,"kind":202,"pos":Vector2(150,480),"pattern":1074}]
	g.stage_elapsed_seconds = 10.1
	g.hp = 40
	g.player = Vector2(300,400)
	g._tick(Vector2.ZERO,false,false,false,Clock.FIXED_STEP_SECONDS)
	check(g.stats.supply_spawned==1 and g.enemies.size()==1 and g.enemies.at(0).kind==202,"actual native update admits due HP supply independently of timeline")
	for i in range(240):
		g._tick(Vector2.ZERO,false,false,false,Clock.FIXED_STEP_SECONDS)
		if g.enemies.at(0).kind==20: break
	var carrier: Dictionary = g.enemies.at(0)
	check(carrier.kind==20,"actual HP supply opens during native ascent")
	g.shots.replace_all([{"pos":carrier.pos,"kind":1,"alive":true,"impact_remaining_seconds":-1}])
	g._resolve_shots()
	g._tick(Vector2.ZERO,false,false,false,Clock.FIXED_STEP_SECONDS)
	check(carrier.kind==202 and carrier.get("rescued",false) and g.items.size()==1 and g.items.at(0).kind==2 and g.explosions.is_empty(),"shooting releases exactly one HP item and carrier escapes without fake explosion")
	for i in range(20): g._tick(Vector2.ZERO,false,false,false,Clock.FIXED_STEP_SECONDS)
	check(g.items.size()==1 and g.stats.supply_spawned==1,"release and scheduled delivery cannot repeat")
	g.player = g.items.at(0).pos-Vector2(25,25)
	var score_before_pickup: int = g.score
	g.hp = 40
	g.energy = 42
	g.power = 3
	g._update_items()
	check(g.score==score_before_pickup+200 and g.hp==70 and g.energy==42 and g.power==3 and g.items.is_empty(),"HP payload heals30 without changing power or energy")
	g.hp = 95
	g._drop_item({"pos":g.player+Vector2(25,25),"kind":2})
	g._update_items()
	check(g.hp==100,"HP payload clamps recovery at100")
	g._load_stage(2,true)
	check(g.supply_director.schedule.size()==7,"carried power3plans four power and three HP supplies")
	g.power = 2
	g._load_stage(2,true)
	check(g.supply_director.schedule.size()==8,"carried power2plans five power and three HP supplies")
	g.power = 1
	g._load_stage(3,true)
	check(g.supply_director.schedule.size()==9,"carried power1at stage3plans six power and three HP supplies")
	g.power = 7
	check(g.supply_director.schedule.size()==9,"midstage power gain cannot change the starting-power delivery budget")
	g.run_settings = g.run_settings.with_boss_rush(true)
	g._load_stage(4)
	check(g.supply_director.schedule.is_empty(),"actual BossRush stage load contains no scheduled supply carriers")
	g.supply_director.schedule = [{"at":0,"kind":202,"pos":Vector2(150,480),"pattern":1074}]
	g.stage_elapsed_seconds = 20
	g.supply_director.advance(g)
	check(g.enemies.is_empty(),"BossRush blocks even an accidentally injected supply schedule")
	g.events = [{"at":0,"action":"spawn","definition_id":201,"position":[150,480],"pattern":1074}]
	g.event_cursor = 0
	g._read_events()
	check(g.enemies.is_empty(),"BossRush cannot restore carriers through stale unvalidated legacy timeline events")
	for id in [101,113,123,133]:
		g.enemies.clear()
		g.items.clear()
		var part: Dictionary = Catalog.create(id,Vector2(100,100))
		g._destroy_enemy(part)
		check(g.items.size()==1 and g.items.at(0).kind==1,"actual BossRush part%d destruction still releases one power item"%id)
	for rush in [false,true]:
		g.run_settings=g.run_settings.with_boss_rush(rush)
		for stage in range(1,6):
			g._load_stage(stage)
			var warning_events: Array=g.events.filter(func(event):return event.action=="banner" and event.name=="warning")
			check(not warning_events.is_empty(),"stage%d rush%s has an authored WARNING event"%[stage,rush])
			if warning_events.is_empty():continue
			g.events=[warning_events[0]]
			var scheduled: Array=g.supply_director.schedule.duplicate(true)
			g.supply_director.damage_supply_count=2
			g.stage_elapsed_seconds=float(g.events[0].at)
			g._read_events()
			check(g.enemies.is_empty(),"warning supply does not precede the existing WARNING dispatch boundary")
			var combat_rng: int=Rng.state
			g.stage_elapsed_seconds+=0.001
			g._read_events()
			var expected_count: int=0 if rush else 1
			check(g.enemies.size()==expected_count and g.banner=="WARNING / BOSS APPROACHING","stage%d rush%s dispatches the intended HP bonus at WARNING start"%[stage,rush])
			if not rush:
				var bonus: Dictionary=g.enemies.at(0)
				check(bonus.kind==202 and bonus.pos.x>=75 and bonus.pos.x<=275 and bonus.pos.y==480 and bonus.pattern==1074,"warning bonus uses the existing HP carrier and approach")
			check(g.supply_director.schedule==scheduled and g.supply_director.damage_supply_count==2 and Rng.state==combat_rng,"warning bonus preserves basic delivery schedule, consumed hit allowance and combat RNG")
			g.supply_director.on_boss_warning(g)
			g._read_events()
			check(g.enemies.size()==expected_count,"repeated WARNING cannot duplicate the stage bonus")
	g.run_settings=g.run_settings.with_boss_rush(false)
	g._load_stage(1)
	g.events=[{"at":0,"action":"banner","name":"mission"}]
	g.stage_elapsed_seconds=0.001
	g._read_events()
	check(g.enemies.is_empty() and not g.supply_director.warning_health_spawned,"MISSION banner does not trigger warning supplies and stage load resets the warning latch")
	print("RESULT: %d checks, %d failures"%[checks,failures])
	g.audio.stop_all()
	g.queue_free()
	await process_frame
	await create_timer(0.2).timeout
	quit(0 if failures==0 else 1)
