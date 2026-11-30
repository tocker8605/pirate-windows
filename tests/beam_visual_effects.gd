extends SceneTree
const Catalog=preload("res://scripts/enemy_catalog.gd")
const Muzzle=preload("res://scripts/beam_muzzle_effect.gd")
const Beams=preload("res://scripts/beam_attack.gd")
const Style=preload("res://scripts/beam_style.gd")
const FX=preload("res://scripts/combat_vfx.gd")
const Rng=preload("res://scripts/random.gd")
const Game=preload("res://scripts/game.gd")
var checks: int=0
var failures: int=0
func check(ok: bool,message: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+message)
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var owner: Dictionary=Catalog.create(95,Vector2(200,70))
	var spec: Dictionary=Catalog.definition(95).beam_profiles[0]
	for pair in [[2.0,1.0],[2.1,3.0],[2.2,5.0],[4.0,5.0],[5.8,5.0],[5.9,3.0],[5.999,1.0003]]:
		var beam: Dictionary=Beams.sample(owner,spec,pair[0])[0]
		check(absf(beam.visual_width-float(pair[1]))<0.002,"visual beam width expands/shrinks within200ms")
		check(beam.width==5 and beam.damaging,"collision remains5px throughout the active phase")
		var direction: Vector2=(beam.end-beam.origin).normalized()
		check(Beams.hits(beam,beam.origin+direction*80+direction.orthogonal()*6.4,4),"visual thinning cannot alter the existing hit width")
	check(Beams.sample(owner,spec,6).is_empty(),"beam disappears after completing the shrink")
	var fx=FX.new()
	var warning: Array=Beams.sample(owner,spec,0.5)
	fx.emit_enemy_beam_sources(warning,1.0/60)
	check(fx.particles.size()==5 and fx.particles.all(func(p):return p.enemy_beam_stage==Muzzle.Stage.CHARGE),"normal stage5 charge uses unchanged core and four enhanced inward particles")
	var charge_core: Dictionary=fx.particles.filter(func(p):return p.get("enemy_beam_core",false))[0]
	var live: Array=Beams.sample(owner,spec,5.8)
	fx.emit_enemy_beam_sources(live,1.0/60)
	var firing_core: Dictionary=fx.particles.filter(func(p):return p.get("enemy_beam_core",false) and p.enemy_beam_stage==Muzzle.Stage.FIRING)[0]
	check(is_equal_approx(spec.surrounding_scale,1.8) and is_equal_approx(charge_core.get("enemy_beam_ring_scale",1)/6.0,0.3),"stage5 surrounding ring and range use30percent of timeout charge scale")
	check(charge_core.size==4.5 and firing_core.size==12,"ordinary surrounding enhancement leaves filled centre circles unchanged")
	check(spec.joined_muzzle and live[0].joined_muzzle,"authored muzzle join flag reaches rendered beam")
	check(firing_core.enemy_beam_inner_color==Style.inner_color(live[0]) and Style.inner_color(live[0])==Style.HOT_CORE_COLOR,"normal beam and circular hot core use identical inner color")
	check(firing_core.size>charge_core.size*2 and firing_core.size*0.8>=9,"stage2has an opaque core large enough to cover the beam junction")
	check(firing_core.enemy_beam_effect and firing_core.life>=0.1,"muzzle cover is a particle drawn in the beam foreground layer")
	check(firing_core.color==Style.core_color(live[0].color,true),"beam outer edge and stage2 particle edge use the identical shared color")
	check(firing_core.color.r>live[0].color.r and firing_core.color.g>live[0].color.g,"active beam outer edge is brighter than the previous dark blue")
	for age in [0.5,3.0]:
		var moving: Dictionary=Catalog.create(95,Vector2(100,100))
		var attached=FX.new()
		attached.emit_enemy_beam_sources(Beams.sample(moving,spec,age),1.0/60)
		var core: Dictionary=attached.particles.filter(func(p):return p.get("enemy_beam_core",false))[0]
		var old_origin: Vector2=core.p
		core.previous_pos=core.p-Vector2(1,2)
		attached.emit(Vector2(-10,-20),Vector2.ZERO,10,1,Color.WHITE)
		var ordinary: Dictionary=attached.particles[-1]
		moving.pos+=Vector2(80,-45)
		attached.emit_enemy_beam_sources(Beams.sample(moving,spec,age),0)
		check(core.p==old_origin+Vector2(80,-45),"charge and firing core follow muzzle translation exactly")
		check(core.previous_pos==old_origin+Vector2(79,-47),"interpolation history follows muzzle without stretching a trail")
		check(ordinary.p==Vector2(-10,-20),"unrelated particles remain in world coordinates")
		moving.pose_angle=PI/3
		attached.emit_enemy_beam_sources([],0)
		check(core.p.distance_to(Beams.sample(moving,spec,age)[0].origin)<0.001,"attached core follows rotating muzzle even between emissions")
		moving.hp=0
		attached.emit_enemy_beam_sources([],0)
		check(attached.particles.size()==1 and is_same(attached.particles[0],ordinary),"boss death immediately removes attached muzzle particles only")
	for invalid in [0,-1,"1.8",null]:
		var document:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Catalog.PATH))
		document.entities["95"].beam_attacks[0].surrounding_scale=invalid
		check(not Catalog.validate_document(document).is_empty(),"surrounding scale rejects nonpositive and nonnumeric authoring")
	for invalid in [0,1,"true",null]:
		var document:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Catalog.PATH))
		document.entities["95"].beam_attacks[0].joined_muzzle=invalid
		check(not Catalog.validate_document(document).is_empty(),"muzzle join flag rejects nonboolean authoring")
	var g=Game.new();g.automatic=false;g.mute=true
	root.add_child(g)
	await process_frame
	g._load_stage(5);g.events=[];g.supply_director.schedule.clear();g.boss=owner
	var performance_fx=FX.new()
	var peak: int=0
	for frame in range(240):
		g.frame+=1
		g.enemy_beams=Beams.sample(owner,spec,3.5+float(frame%60)/60)
		performance_fx.observe(g)
		peak=maxi(peak,performance_fx.particles.filter(func(p):return p.get("enemy_beam_effect",false)).size())
	check(peak<70,"sustained muzzle effects retain a bounded live particle count")
	check(performance_fx.particles.all(func(p):return not p.get("enemy_beam_effect",false) or p.get("enemy_beam_source",false)),"beam visuals emit only muzzle particles, with no particles along the ray")
	g.enemy_beams=[]
	for frame in range(20):g.frame+=1;performance_fx.observe(g)
	check(performance_fx.particles.all(func(p):return not p.get("enemy_beam_effect",false)),"cooldown clears both stages promptly")
	g.audio.stop_all();g.queue_free();await process_frame;await create_timer(0.2).timeout
	print("RESULT: %d checks, %d failures"%[checks,failures]);quit(0 if failures==0 else 1)
