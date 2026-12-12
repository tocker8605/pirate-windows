extends SceneTree
const Catalog=preload("res://scripts/enemy_catalog.gd")
const Game = preload("res://scripts/game.gd")
const Art = preload("res://scripts/renewed_art.gd")
const Fire = preload("res://tests/fixtures/fire_probe.gd")
const Boss = preload("res://scripts/boss.gd")
const Scenery = preload("res://scripts/scenery.gd")
const FX = preload("res://scripts/combat_vfx.gd")
const Clock = preload("res://scripts/timing.gd")
var checks: int = 0
var failures: int = 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error("FAIL: "+message)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var document: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Catalog.PATH))
	var invalid: Dictionary=document.duplicate(true)
	invalid.entities["1"].damage_smoke.below_hp=2
	check(not Catalog.validate_document(invalid).is_empty(),"obsolete fixedHP smoke field is rejected")
	invalid=document.duplicate(true)
	invalid.entities["1"].damage_smoke.erase("below_ratio")
	check(not Catalog.validate_document(invalid).is_empty(),"damage smoke requires a relative threshold")
	for kind in Catalog.ids():
		var definition: Dictionary=Catalog.definition(kind)
		if definition.role=="supply":continue
		var actor: Dictionary=Catalog.create(kind,Vector2.ZERO)
		check(is_equal_approx(Catalog.smoke_threshold(actor),float(actor.max_hp)*0.4),"entity%d smoke uses40percent of maximumHP"%kind)
		actor.hp=float(actor.max_hp)*0.4
		check(not Catalog.smoking(actor),"entity%d does not smoke at exactly40percent"%kind)
		actor.hp-=minf(1,actor.hp/2)
		check(Catalog.smoking(actor),"entity%d smokes below40percent"%kind)
		actor.hp=0
		check(not Catalog.smoking(actor),"entity%d stops damage smoke when dead"%kind)
		var overridden: Dictionary=Catalog.create(kind,Vector2.ZERO,0,{"hp":float(definition.hp)*2})
		check(is_equal_approx(Catalog.smoke_threshold(overridden),float(overridden.max_hp)*0.4),"entity%d smoke follows overridden maximumHP"%kind)
	var art = Art.new()
	check(art.enemy_texture(1).resource_path.ends_with("crescent_scout.png"),"regular enemies resolve independent PNGs")
	check(art.enemy_texture(94).resource_path.ends_with("stage04/body.png"),"current boss artwork remains unchanged")
	var raw: Image = art.enemy_texture(131).get_image()
	for kind in [131,132]:
		var body = {"pos":Vector2(200,60 if kind==131 else 130),"velocity":Vector2.ZERO}
		var arm = {"kind":kind,"pos":Vector2.ZERO,"velocity":Vector2.ZERO,"pattern":0,"hp":600}
		Boss.attach(arm,body)
		var muzzle: Vector2 = Boss.claw_muzzle(arm)
		var local: Vector2 = muzzle-(arm.pos-Vector2(0,50))
		if kind==132: local.x = 50-local.x
		var point := Vector2i(local/Vector2(50,100)*Vector2(raw.get_size()))
		check(raw.get_pixelv(point).a<0.05,"arm%d firing point is inside the transparent claw opening"%kind)
		var finger_offset := Vector2i(roundi(raw.get_width()*40.0/268.0),0)
		var left: Color = raw.get_pixelv(point-finger_offset)
		var right: Color = raw.get_pixelv(point+finger_offset)
		check(left.a>0.5 and right.a>0.5,"arm%d muzzle is between actual opaque claw fingers"%kind)
		var shots: Array = Fire.burst(arm,Vector2(170,400),2,0,body)
		check(shots.size()==2 and shots.all(func(shot): return shot.pos==muzzle),"arm%d all projectile kinds spawn in the claw opening"%kind)
		var prep: Dictionary = Scenery.preparation(arm,body)
		check(prep.pos+Vector2(25,25)==muzzle,"arm%d preparation centre matches projectile muzzle"%kind)
	var g = Game.new()
	g.automatic = false
	g.mute = true
	root.add_child(g)
	await process_frame
	g._load_stage(4)
	g.delta_seconds = 0.03
	g.events = []
	g.death_remaining_seconds = 0.03
	g.frame = 1
	var fx = g.view.vfx
	fx.reset()
	fx.observe(g)
	fx.emit(Vector2(100,100),Vector2.ZERO,30,10,FX.SMOKE_COLOR,true)
	g.scroll_speed = (2/0.03)
	g.frame += 1
	fx.observe(g)
	check(is_equal_approx(fx.particles[0].p.y,102),"smoke follows slow scroll2px per authored unit")
	g.scroll_speed = (10/0.03)
	g.frame += 1
	fx.observe(g)
	check(is_equal_approx(fx.particles[0].p.y,112),"existing smoke immediately follows changed scroll speed10")
	g.delta_seconds = Clock.FIXED_STEP_SECONDS
	g.scroll_speed = (18/0.03)
	g.frame += 1
	fx.observe(g)
	check(is_equal_approx(fx.particles[0].p.y,122),"smoke advection uses the native60Hz conversion")
	g.scroll_speed = (0/0.03)
	g.frame += 1
	fx.observe(g)
	check(is_equal_approx(fx.particles[0].p.y,123),"zero scroll retains minimum60px/s downward smoke motion")
	g.scroll_speed = 10
	g.frame += 1
	fx.observe(g)
	check(is_equal_approx(fx.particles[0].p.y,124),"slow scroll below minimum also moves smoke60px/s")
	fx.emit_smoke(Vector2(120,150),12)
	check(fx.particles[-1].color.r<0.1 and fx.particles[-1].v.y==0 and is_equal_approx(fx.particles[-1].life,0.84),"damage smoke is dark and longer-lived without baked vertical drift")
	check(fx.smoke_puff.get_image().get_pixel(32,32).a>0.99,"texture retains its soft shape while particle alpha controls opacity")
	fx.reset()
	g.render_hp = 25
	g.death_remaining_seconds = 0
	g.enemies.append({"kind":1,"pos":Vector2(200,100),"velocity":Vector2.ZERO,"hp":1})
	for i in range(4):
		g.frame += 1
		fx.observe(g)
	var emitted: int = 0
	for particle in fx.particles:
		if particle.smoke: emitted += 1
	var pilot_smoke:Array=fx.particles.filter(func(p):return p.smoke and p.p.y>g.player.y)
	var enemy_smoke:Array=fx.particles.filter(func(p):return p.smoke and p.p.y<g.player.y)
	check(emitted==3 and pilot_smoke.size()==1 and enemy_smoke.size()==2,"pilot emits half the previous smoke while enemy emission count stays unchanged")
	check(is_equal_approx(pilot_smoke[0].color.a,0.5) and is_equal_approx(enemy_smoke[0].color.a,0.5),"pilot and enemy damage smoke both use50percent opacity")
	g.audio.stop_all()
	await create_timer(0.15).timeout
	g.queue_free()
	await process_frame
	await create_timer(0.2).timeout
	print("RESULT: %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)
