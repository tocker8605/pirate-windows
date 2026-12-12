extends SceneTree
const Game=preload("res://scripts/game.gd")
const Catalog=preload("res://scripts/enemy_catalog.gd")
const Rng=preload("res://scripts/random.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+message)
func _initialize()->void:call_deferred("run")
func run()->void:
	var g=Game.new();g.automatic=false;g.mute=true
	root.add_child(g);await process_frame;g.set_process(false)
	g._load_stage(4);g.events=[];g.enemies.clear();g.boss={}
	g.death_remaining_seconds=0.03;g.render_hp=100;g.scroll_speed=0
	g.delta_seconds=1.0/60
	var fx=g.view.vfx;fx.reset()
	var gameplay_rng:int=Rng.state
	for kind in range(1,9):g._bullet(Vector2(kind*40,100),Vector2(0,200),kind)
	check(g.enemy_shot_events.size()==8,"every projectile records one launch event")
	# A projectile may move or be removed before the presentation snapshot.
	for bullet in g.bullets:bullet.pos.y+=20
	g.bullets.clear();g.frame+=1;fx.observe(g)
	var muzzle:Array=fx.particles.filter(func(p):return p.get("enemy_projectile_effect","")=="muzzle")
	check(muzzle.size()==24 and g.enemy_shot_events.is_empty(),"all launches emit once even if bullets were immediately removed")
	for kind in range(1,9):
		check(muzzle.filter(func(p):return p.p==Vector2(kind*40,100)).size()==3,"launch particles use original emission point for every bullet kind")
	var snapshot:String=var_to_str(fx.particles);fx.observe(g)
	check(var_to_str(fx.particles)==snapshot,"same-frame observation cannot replay a launch")
	for kind in [1,3,4,5,6,7,8]:g._bullet(Vector2(kind*40,100),Vector2(0,200),kind)
	g.frame+=1;fx.observe(g)
	for i in range(30):
		g.frame+=1
		for bullet in g.bullets:bullet.pos.y+=2
		fx.observe(g)
	check(fx.particles.is_empty(),"normal plasma streak and fireball projectiles produce no in-flight particles")
	g.bullets.clear();fx.reset();g.delta_seconds=0.06
	g._bullet(Vector2(100,100),Vector2(0,200),2)
	g.frame+=1;fx.observe(g)
	var smoke:Array=fx.particles.filter(func(p):return p.get("enemy_projectile_effect","")=="missile_smoke")
	check(smoke.size()==2 and smoke.all(func(p):return p.smoke and is_equal_approx(p.color.a,0.5) and p.size>=2.5 and is_equal_approx(p.life,0.3)),"missile emits two larger translucent smoke puffs per60ms")
	check(fx.particles.filter(func(p):return p.get("enemy_projectile_effect","")=="missile_flame").size()==1,"missile keeps a compact propulsion spark")
	for i in range(3):g.frame+=1;fx.observe(g)
	check(fx.particles.filter(func(p):return p.get("enemy_projectile_effect","")=="missile_smoke").size()==8,"missile tail is denser than the old single120ms glow")
	g.bullets.clear();g.frame+=1;fx.observe(g)
	check(fx.particles.all(func(p):return p.age>0),"removed missiles stop emitting while existing smoke fades")
	var tracked:Dictionary=fx.particles.filter(func(p):return p.get("enemy_projectile_effect","")=="missile_smoke")[-1]
	g.delta_seconds=1.0/60
	for scroll in [300,0]:
		var previous:Vector2=tracked.p
		var velocity:Vector2=tracked.v
		g.scroll_speed=scroll;g.frame+=1;fx.observe(g)
		check(tracked.p.is_equal_approx(previous+velocity*g.delta_seconds),"missile smoke ignores scroll and minimum downward flow")
	check(tracked.smoke and not tracked.scroll_advection,"missile retains smoke rendering while opting out of scrolling")
	check(Rng.state==gameplay_rng,"launch effects and missile smoke never consume gameplay RNG")
	fx.reset();g.delta_seconds=0.03
	g.boss=Catalog.create(94,Vector2(200,30));g.boss.hp=300
	for i in range(8):g.frame+=1;fx.observe(g)
	check(fx.particles.filter(func(p):return p.smoke).size()==24,"damaged hull smoke cadence is unchanged")
	g._bullet(Vector2(50,100),Vector2.DOWN,1);g._load_stage(1)
	check(g.enemy_shot_events.is_empty(),"stage changes clear queued launch events")
	fx.reset()
	check(fx.projectile_trail_clock==0 and fx.missile_trail_clock==0 and fx.trail_clock==0,"reset clears independent particle clocks")
	g.audio.stop_all();g.queue_free();await process_frame;await create_timer(0.2).timeout
	print("RESULT: %d checks, %d failures"%[checks,failures]);quit(0 if failures==0 else 1)
