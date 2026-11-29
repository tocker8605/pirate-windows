extends SceneTree
const Game = preload("res://scripts/game.gd")
const Title = preload("res://scripts/title.gd")
const Scenery = preload("res://scripts/scenery.gd")
var count: int = 0
var failures: int = 0
func check(ok: bool, message: String) -> void:
	count += 1
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error("FAIL: "+message)
func key(game: Node, code: int) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	game._unhandled_key_input(event)
	var release := InputEventKey.new()
	release.keycode = code
	release.pressed = false
	game._unhandled_key_input(release)
func enemy(kind: int, y: int) -> Dictionary: return {"kind":kind,"pos":Vector2(100,y)}
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var title = Title.new()
	check(title.screen==title.SPLASH and title.splash_remaining==title.SPLASH_DURATION,"original publisher loading image precedes Space screen")
	title.advance(0.025)
	check(title.screen==title.RANKING and title.splash_remaining==0,"title waits for Space without auto-start")
	check(title.confirm()=="opening" and title.panel_offset()==3,"Space triggers original opening")
	title.advance(1.125)
	check(title.screen==title.OPENING and title.panel_offset()==120 and is_equal_approx(title.background_scroll(),45),"opening midpoint preserves 104px/s panel and40px/s background speeds")
	title.advance(1.225)
	check(title.screen==title.MAIN and title.main_selection==0 and title.panel_offset()==250 and is_equal_approx(title.background_scroll(),94),"opening enters menu at same 2.35-second opening duration")
	title.advance(12.500)
	check(title.background_scroll()==479,"title background stops at original 479px limit")
	title.navigate(KEY_DOWN)
	check(title.screen==title.MAIN and title.main_selection==1,"original Boss Rush menu entry")
	title.confirm()
	check(title.screen==title.SETTINGS and title.settings_selection==0 and title.boss_rush,"Boss Rush opens original settings screen")
	title.navigate(KEY_RIGHT)
	check(title.difficulty==4,"settings starts directly on difficulty")
	title.navigate(KEY_LEFT)
	check(title.difficulty==3,"difficulty remains adjustable without speed row")
	for i in range(3): title.navigate(KEY_DOWN)
	check(title.screen==title.SETTINGS and title.settings_selection==3 and title.confirm()=="play","third original weapon entry starts selected mode")
	title.reset()
	check(title.screen==title.RANKING and title.opening_elapsed==0 and title.background_scroll()==0 and title.difficulty==3,"return to title resets animation but retains settings")
	title.screen = title.SETTINGS
	title.settings_selection = 1
	title.navigation_input(KEY_DOWN,true)
	check(title.screen==title.SETTINGS and title.settings_selection==2,"one menu press advances exactly one weapon")
	title.repeat_navigation(0.12)
	title.navigation_input(KEY_DOWN,true,true)
	check(title.screen==title.SETTINGS and title.settings_selection==2,"short hold and operating-system echo do not skip a weapon")
	title.navigation_input(KEY_DOWN,false)
	title.repeat_navigation(1.0)
	check(title.screen==title.SETTINGS and title.settings_selection==2,"released arrow cannot repeat")
	title.navigation_input(KEY_UP,true)
	title.repeat_navigation(0.34)
	check(title.screen==title.SETTINGS and title.settings_selection==1,"held arrow waits for the initial repeat delay")
	title.repeat_navigation(0.02)
	check(title.screen==title.SETTINGS and title.settings_selection==0,"held arrow repeats after the initial delay")
	title.navigation_input(KEY_UP,false)
	title.navigation_input(KEY_DOWN,true)
	title.repeat_navigation(1.0)
	check(title.screen==title.SETTINGS and title.settings_selection==2,"a stalled frame repeats only once rather than jumping through the menu")
	title.repeat_navigation(0.14)
	check(title.screen==title.SETTINGS and title.settings_selection==2,"subsequent repeats wait for their interval")
	title.repeat_navigation(0.02)
	check(title.screen==title.SETTINGS and title.settings_selection==3,"held arrow repeats at the configured interval")
	title.confirm()
	check(title.navigation_key==0,"confirm clears held navigation before changing screens")
	title.reset()
	var clouds: Array = Scenery.initial_clouds()
	check(clouds==[Vector2(120,400),Vector2(320,20)],"original two cloud starting positions")
	Scenery.advance_clouds(clouds,(2)/0.03,0.03)
	check(clouds==[Vector2(120,403),Vector2(320,23)],"clouds advance floor(2x1.5)=3px")
	Scenery.advance_clouds(clouds,(19.8)/0.03,0.03)
	check(clouds[0].y==432 and clouds[1].y==52,"clouds accelerate to floor(19.8x1.5)=29px")
	clouds = [Vector2(240,480),Vector2(320,480)]
	Scenery.advance_clouds(clouds,(0)/0.03,0.03)
	check(clouds[0].y==480,"cloud reset threshold is strict Y>480")
	Scenery.advance_clouds(clouds,(2)/0.03,0.03)
	check(clouds==[Vector2(340,-300),Vector2(-50,-300)],"cloud recycle offsets are +100/+50 and X wrap is >340")
	clouds = [Vector2(340,480),Vector2(290,480)]
	Scenery.advance_clouds(clouds,(2)/0.03,0.03)
	check(clouds==[Vector2(-50,-300),Vector2(340,-300)],"clouds wrap independently at exact X boundary")
	check(Scenery.preparation(enemy(22,50),{}).is_empty(),"100x100 enemy preparation hidden at Y=50")
	var visual: Dictionary = Scenery.preparation(enemy(22,51),{})
	check(visual.pos==Vector2(100,51) and visual.rect==Rect2i(200,100,50,50),"enemy Y=51 shows preparation frame 1 centred on projectile port")
	visual = Scenery.preparation(enemy(22,52),{})
	check(visual.rect==Rect2i(200,0,50,50),"enemy Y=52 switches to original preparation frame 0")
	check(not Scenery.preparation(enemy(131,174),{"pos":Vector2(200,109)}).is_empty(),"boss left preparation visible below Y=110")
	check(Scenery.preparation(enemy(131,175),{"pos":Vector2(200,110)}).is_empty(),"boss left preparation hidden at Y=110")
	check(Scenery.preparation(enemy(132,155),{"pos":Vector2(200,90)}).is_empty(),"boss right preparation hidden at Y=90")
	check(not Scenery.preparation(enemy(132,156),{"pos":Vector2(200,91)}).is_empty(),"boss right preparation visible above Y=90")
	var game = Game.new()
	game.automatic = false
	game.mute = true
	root.add_child(game)
	await process_frame
	key(game,KEY_SPACE)
	check(game.music_track=="title" and game.music.playing,"title music begins with original Space opening")
	game.title.advance(2.350)
	key(game,KEY_SPACE)
	for i in range(1): key(game,KEY_DOWN)
	key(game,KEY_SPACE)
	game._tick(Vector2.ZERO,false,false,false,0.03)
	game._tick(Vector2.ZERO,false,false,false,0.03)
	check(game.state=="playing" and game.run_settings.weapon==1 and game.music_track=="bgm01","original New Game -> weapon menu starts stage 1 music")
	game._tick(Vector2.ZERO,false,false,false,0.03)
	check(game.background_y==3340 and is_equal_approx(game.scroll_speed,19.8/0.03) and game.clouds[0].y==429,"scroll, easing, then cloud movement follow original order")
	var before: Array = game.clouds.duplicate()
	game._load_stage(2,true)
	game.delta_seconds = 0.03
	check(game.clouds==before and game.music_track=="bgm02","stage transition retains cloud state and switches BGM")
	# Original fload Case 4: slow entry across the long background, not the takeoff loop.
	game.run_settings = game.run_settings.with_boss_rush(false)
	game._load_stage(4)
	game.delta_seconds = 0.03
	check(game.background_y==3360 and game.map_mode==2 and game.scroll_speed==(2/0.03) and game.scroll_target==(2/0.03),"normal stage 4 uses original slow-entry initialization")
	var slow_entry_ok: bool = true
	for tick in range(1,601):
		game.invulnerability_seconds = 3.0
		game._tick(Vector2.ZERO,false,false,false,0.03)
		slow_entry_ok = slow_entry_ok and game.background_y==3360-tick*2 and game.scroll_speed==(2/0.03) and game.map_mode==2
	check(slow_entry_ok and game.background_y==2160,"all first 600 stage-4 ticks move 2px without premature background repetition")
	game._tick(Vector2.ZERO,false,false,false,0.03)
	check(game.background_y==2158 and game.scroll_target==(25/0.03) and is_equal_approx(game.scroll_speed,2.2/0.03),"stage-4 t20 event begins acceleration only on tick 601")
	game.background_y = 1442
	game.scroll_speed = (2/0.03)
	game.scroll_target = (2/0.03)
	game._update_scenery()
	check(game.background_y==1440,"stage-4 mode2 does not wrap at exact Y1440")
	game._update_scenery()
	check(game.background_y==1918,"stage-4 mode2 wraps below Y1440 by exactly 480px")
	for earlier in range(1,4):
		game._load_stage(earlier)
		game.delta_seconds = 0.03
		check(game.map_mode==1 and game.scroll_speed==(20/0.03),"normal stage %d retains original takeoff speed and mode"%earlier)
	game.run_settings = game.run_settings.with_boss_rush(true)
	game._load_stage(4)
	game.delta_seconds = 0.03
	check(game.background_y==480 and game.map_mode==3 and is_equal_approx(game.scroll_speed,2/0.03),"Boss Rush stage4 starts in the lunar cavern at its configured scroll speed")
	game.run_settings = game.run_settings.with_boss_rush(false)
	for stage in range(1,5):
		game._load_stage(stage)
		game.delta_seconds = 0.03
		check(game.music_track=="bgm%02d"%stage and game.music.playing,"stage %d starts its original MIDI arrangement"%stage)
		check(game.music.stream.get_length()>120 and not game.music.stream.loop,"stage %d plays its Ogg music once"%stage)
		for row in game.events:
			if int(row.get("definition_id",0)) in [91,92,93,94]:
				game.frame = roundi(float(row.at)/0.03)+1
				game.stage_elapsed_seconds = game.frame*0.03
		while game.event_cursor<game.events.size() and float(game.events[game.event_cursor].at)<game.stage_elapsed_seconds:
			game.enemies.clear()
			game._read_events()
		check(game.music_track=="boss01" and game.music.playing,"stage %d replaces BGM with original boss track"%stage)
	key(game,KEY_P)
	check(game.music.stream_paused,"pause suspends music transport")
	key(game,KEY_P)
	check(not game.music.stream_paused,"resume continues music transport")
	game.mute = false
	key(game,KEY_M)
	check(game.mute and game.music.volume_db== -80,"M mutes music and effects together")
	game.run_settings = game.run_settings.with_boss_rush(false)
	game._load_stage(3)
	game.delta_seconds = 0.03
	key(game,KEY_ESCAPE)
	check(game.state=="menu" and game.title.screen==game.title.RANKING and not game.music.playing,"return to title restores original waiting screen and stops BGM")
	key(game,KEY_SPACE)
	game.title.advance(2.350)
	key(game,KEY_DOWN)
	key(game,KEY_DOWN)
	key(game,KEY_SPACE)
	game._tick(Vector2.ZERO,false,false,false,0.03)
	game._tick(Vector2.ZERO,false,false,false,0.03)
	check(game.state=="playing" and game.stage==3 and game.music_track=="bgm03","original Continue entry resumes latest stage")
	game._return_title()
	key(game,KEY_SPACE)
	game.title.advance(2.350)
	key(game,KEY_DOWN)
	key(game,KEY_SPACE)
	for i in range(1): key(game,KEY_DOWN)
	key(game,KEY_SPACE)
	game._tick(Vector2.ZERO,false,false,false,0.03)
	game._tick(Vector2.ZERO,false,false,false,0.03)
	check(game.run_settings.boss_rush and game.events.size()==6 and game.music_track=="","original Boss Rush entry loads stage11 and waits for boss music")
	game.frame = 181
	game.stage_elapsed_seconds = game.frame*0.03
	game._read_events()
	check(game.music_track=="boss01" and game.stats.boss_spawned,"Boss Rush starts boss music at original event")
	game._finish_stage()
	check(game.music_track=="boss01" and game.music.playing,"original boss music continues during destruction sequence")
	for i in range(241): game._tick(Vector2.ZERO,false,false,false,0.03)
	check(game.stage==2 and game.events.size()==7 and game.run_settings.boss_rush,"Boss Rush campaign uses next original alternate event data")
	for number in range(1,5):
		game._load_stage(number)
		game.delta_seconds = 0.03
		game.frame = 300
		game.stage_elapsed_seconds = game.frame*0.03
		while game.event_cursor<game.events.size() and float(game.events[game.event_cursor].at)<game.stage_elapsed_seconds:
			game.enemies.clear()
			game._read_events()
		check(game.run_settings.boss_rush and game.event_cursor==[0,6,7,8,7][number] and game.boss.get("stage",0)==number and game.music_track=="boss01","Boss Rush stage %d reads complete original alternate events and music"%number)
	game.run_settings=game.run_settings.with_boss_rush(false)
	game._load_stage(5)
	check(game.music_track=="title" and game.music.playing,"stage5 uses the same title BGM")
	check(is_same(game.music.stream,game.audio.music_stream("title")),"stage5 reuses the prepared title audio resource")
	var boss_at: float=game.events.filter(func(e):return e.action=="spawn" and e.definition_id==95)[0].at
	game.events=game.events.filter(func(e):return is_equal_approx(float(e.at),boss_at))
	game.event_cursor=0;game.stage_elapsed_seconds=boss_at+0.001;game._read_events()
	check(game.music_track=="boss01" and game.music.playing,"stage5 boss still switches to its existing boss BGM")
	print("RESULT: %d checks, %d failures"%[count,failures])
	game._stop_music()
	await create_timer(0.15).timeout
	game.queue_free()
	await process_frame
	# Allow the freed audio player to leave the asynchronous mixer.
	await create_timer(0.2).timeout
	quit(0 if failures==0 else 1)
