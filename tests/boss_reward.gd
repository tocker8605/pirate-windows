extends SceneTree
const Game=preload("res://scripts/game.gd")
const Catalog=preload("res://scripts/enemy_catalog.gd")
const Rules=preload("res://scripts/enemy_rules.gd")
var checks: int=0
var failures: int=0
func check(ok: bool,message: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+message)
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var g=Game.new();g.automatic=false;g.mute=true
	root.add_child(g);await process_frame;g.set_process(false)
	for rush in [false,true]:
		for difficulty in [1,3,5]:
			g.run_settings=g.run_settings.with_boss_rush(rush).with_difficulty(difficulty)
			for stage in range(1,6):
				for remaining in [32.01,0.01,-1.0]:
					g._load_stage(stage);g.events=[];g.supply_director.schedule.clear()
					g.boss=Catalog.create(90+stage,Vector2(200,80))
					g.boss_timeout.start(g.boss,stage)
					g.boss_timeout.elapsed=g.boss_timeout.limit-remaining
					var seconds: int=maxi(0,ceili(remaining))
					var points: int=Rules.score(90+stage,difficulty)
					var bonus: int=seconds*int(points*0.02)
					g.score=123
					g._damage_boss(g.boss.hp)
					check(g.score==123+points+bonus and g.last_score==g.score,"body and time bonus awarded once at lethal hit")
					check(g.boss_reward.name==Catalog.definition(90+stage).display_name and g.boss_reward.boss_bonus==points,"summary identifies body and difficulty-scaled reward")
					check(g.boss_reward.seconds==seconds and g.boss_reward.time_rate==int(points*0.02) and g.boss_reward.time_bonus==bonus,"summary freezes HUD seconds and two-percent multiplier")
					check(g.boss_reward.total==points+bonus and g.boss_reward.rows[2].runs[1].text==str(points+bonus),"prepared TOTAL BONUS matches the awarded sum")
					check(g.boss_reward.rows[2].runs[0].pos.y-g.boss_reward.rows[1].runs[0].pos.y==g.boss_reward.rows[0].runs[0].pos.y-g.boss_reward.title_pos.y,"TOTAL gap matches DESTROYED to BOSS gap")
					check(g.boss_timeout.remaining()==-1 and g.boss_timeout.finished,"defeat hides timer without losing reward seconds")
					var snapshot: Dictionary=g.boss_reward.duplicate(true)
					g._finish_stage();g.delta_seconds=0.5;g._update_lifecycle()
					check(g.score==123+points+bonus and g.boss_reward==snapshot,"destruction countdown cannot duplicate rewards or change summary")
					g.flow.pause(g);g.flow.resume(g)
					check(g.boss_reward==snapshot,"pause preserves the summary")
					g._complete_stage()
					check(g.last_score==123+points+bonus,"stage transition or final clear preserves bonus")
	g._load_stage(2)
	check(g.boss_reward.is_empty(),"stage load clears old summary")
	g.boss=Catalog.create(92,Vector2(200,80));g.boss_timeout.start(g.boss,2)
	g.boss_timeout.elapsed=40;g.boss.hp=1;g.beam_remaining_ticks=1;g.player=Vector2(175,300)
	g._apply_beam()
	check(g.boss_defeated and g.boss_reward.seconds==35,"player beam kill also captures remaining seconds")
	g.audio.stop_all();g.queue_free();await process_frame;await create_timer(0.2).timeout
	print("RESULT: %d checks, %d failures"%[checks,failures]);quit(0 if failures==0 else 1)
