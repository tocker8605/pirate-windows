extends SceneTree
const Game=preload("res://scripts/game.gd")
const Catalog=preload("res://scripts/enemy_catalog.gd")
const BeamStyle=preload("res://scripts/beam_style.gd")
const Beams=preload("res://scripts/beam_attack.gd")
const Geometry=preload("res://scripts/entity_geometry.gd")
const Pilot=preload("res://scripts/pilot_geometry.gd")
const Actions=preload("res://scripts/combat_actions.gd")
const FX=preload("res://scripts/combat_vfx.gd")
const Muzzle=preload("res://scripts/beam_muzzle_effect.gd")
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
	g.run_settings=g.run_settings.with_boss_rush(true)
	g._load_stage(1);g.events=[];g.supply_director.schedule.clear()
	var timer=g.boss_timeout
	check(timer.remaining()==-1,"timer hidden before boss spawn")
	var before_rng:int=Rng.state
	for stage in range(1,6):
		var boss:Dictionary=Catalog.create(90+stage,Vector2(200,80))
		timer.start(boss,stage)
		var limit:int=[75,75,75,75,175][stage-1]
		check(timer.remaining()==limit,"correct per-stage deadline")
		check(timer.advance(g.player,limit-0.001).is_empty() and not timer.triggered,"no early timeout")
		var warning:Array=timer.advance(g.player,0.001)
		check(timer.triggered and timer.remaining()==0 and warning.size()==1,"deadline immediately creates one boss telegraph")
		for i in range(1):
			var beam:Dictionary=warning[i]
			var aim:Vector2=(g.player+Pilot.COCKPIT-beam.origin).normalized()
			var expected_origin: Vector2=Geometry.sprite_center(boss,Catalog.for_actor(boss))
			if stage==3:expected_origin=Geometry.image_point(Catalog.for_actor(boss),boss.pos,Vector2(626.0/1250.0,663.5/1222.0))
			if stage==4:expected_origin=Geometry.image_point(Catalog.for_actor(boss),boss.pos,Vector2(556.5/1112.0,734.0/1210.0))
			check(is_same(beam.source,boss) and beam.origin.distance_to(expected_origin)<0.001,"beams originate at authored chest for stage3/4 and unchanged centre for other bosses")
			check(not beam.damaging and beam.visual_width==1 and (beam.end-beam.origin).normalized().distance_to(aim)<0.001,"telegraph aims exactly at player cockpit")
		check(timer.advance(g.player,1.999).all(func(b):return not b.damaging),"full two-second prediction window")
		check(timer.advance(g.player,0.001).all(func(b):return b.damaging and absf(b.visual_width-1)<0.001),"firing starts at2seconds with thin visual width")
		check(timer.advance(g.player,0.1).all(func(b):return absf(b.visual_width-8)<0.001),"original200ms growth envelope retained")
		check(timer.advance(g.player,0.1).all(func(b):return absf(b.visual_width-15)<0.001 and b.width==15 and b.color.r>b.color.b),"single active red beam reaches15pixels with matching hit width")
		for phase in [0.0,1.0,2.0,3.0,4.0,1000.0]:
			timer.elapsed=limit+2+phase
			var beams:Array=timer.advance(g.player,0)
			for i in range(1):
				var beam:Dictionary=beams[i]
				var aim:Vector2=(g.player+Pilot.COCKPIT-beam.origin).normalized()
				check(beam.damaging and (beam.end-beam.origin).normalized().distance_to(aim)<0.001,"single beam keeps exact aim without oscillation or expiry")
		var full_beam:Dictionary=timer.advance(g.player,0)[0]
		var along:Vector2=(full_beam.end-full_beam.origin).normalized()
		var center:Vector2=full_beam.origin+along*100
		check(Beams.hits(full_beam,center+along.orthogonal()*11.4,4),"15px beam and4px cockpit radius hit within11.5px")
		check(not Beams.hits(full_beam,center+along.orthogonal()*11.6,4),"15px beam does not damage outside actual thickness")
		g.player=Vector2(25,325)
		timer.elapsed=limit+2
		var retargeted:Array=timer.advance(g.player,0)
		var direction:Vector2=(retargeted[0].end-retargeted[0].origin).normalized()
		check(direction.dot((g.player+Pilot.COCKPIT-retargeted[0].origin).normalized())>0.9999,"single beam precisely retargets moving player")
	for stage in [3,4]:
		var boss:Dictionary=Catalog.create(90+stage,Vector2(200,80))
		timer.start(boss,stage);timer.elapsed=77.5
		var first:Vector2=timer.advance(g.player,0)[0].origin
		boss.pos+=Vector2(30,-20)
		check(timer.advance(g.player,0)[0].origin.distance_to(first+Vector2(30,-20))<0.001,"chest muzzle follows boss movement")
		boss.pose_angle=0.25
		check(timer.advance(g.player,0)[0].origin.distance_to(Geometry.world_point(boss,timer.beam_profile.origin))<0.001,"chest muzzle uses shared rigid pose geometry")
	check(Rng.state==before_rng,"timeout tracking consumes no gameplay randomness")
	timer.reset()
	g.events=[{"at":0,"action":"spawn","definition_id":91,"position":[200,-100]}]
	g.stage_elapsed_seconds=0.01;g.event_cursor=0;g._read_events()
	check(is_same(timer.owner,g.boss) and timer.remaining()==75,"actual boss spawn arms timer")
	g.events=[]
	timer.elapsed=75
	var warning:Array=timer.advance(g.player,0)
	var fx=FX.new();fx.emit_enemy_beam_sources(warning,1.0/60)
	var cores:Array=fx.particles.filter(func(p):return p.get("enemy_beam_core",false))
	check(fx.particles.size()>=13 and cores.size()==1 and cores[0].size==6,"timeout charge keeps12inward particles with a compact central core")
	check(cores[0].get("enemy_beam_charge_strength",1)==6,"timeout charge enables threatening rings")
	timer.elapsed=77.25
	fx.emit_enemy_beam_sources(timer.advance(g.player,0),1.0/60)
	var firing_core:Dictionary=fx.particles.filter(func(p):return p.get("enemy_beam_core",false) and p.enemy_beam_stage==Muzzle.Stage.FIRING)[0]
	check(is_equal_approx(cores[0].size,6) and is_equal_approx(firing_core.size,12*1.3),"timeout firing circle grows30percent while charge circle stays compact")
	check(firing_core.get("enemy_beam_outline_width",0)==2 and firing_core.enemy_beam_outline_color.g<firing_core.color.g,"timeout firing circle has2px pink outer border")
	var firing:Dictionary=timer.advance(g.player,0)[0]
	var outside_fx=FX.new()
	outside_fx.emit_enemy_beam_sources([firing],1.0/60)
	var radial_particles:Array=outside_fx.particles.filter(func(p):return not p.get("enemy_beam_core",false) and p.p.distance_to(firing.origin)>BeamStyle.core_radius(firing_core.size))
	check(radial_particles.size()==ceili(3*float(timer.settings.firing_surrounding_scale)),"timeout radial particles spawn beyond the firing circle")
	check(outside_fx.particles.filter(func(p):return not p.get("enemy_beam_core",false)).all(func(p):return p.color==firing.edge_color),"timeout firing particles share the light pink beam and muzzle border color")
	check(firing.joined_muzzle and firing.particles_outside_core,"timeout beam explicitly joins muzzle and exposes outer particles")
	var widths:Vector2=BeamStyle.layer_widths(firing)
	check(widths==Vector2(12,16) and is_equal_approx((widths.y-widths.x)/2,2),"timeout line has12px bright core and2px pink border per side")
	check(firing.width==15,"visual layer changes preserve existing15px hit width")
	check(firing.bright_color==Color("#fffafa") and firing.edge_color==Color("#ffd3e2"),"timeout beam uses near-white pink centre and previous inner pink outside, no dark red border")
	check(firing.bright_color.g>firing.edge_color.g and firing.bright_color!=Color.WHITE,"beam centre is brighter than border but never white")
	check(firing_core.color==firing.bright_color and firing_core.enemy_beam_outline_color==firing.edge_color and firing_core.get("enemy_beam_uniform_core",false),"muzzle circle and beam share the same two-tone palette without white hot spot")
	g._load_stage(5);g.events=[];g.supply_director.schedule.clear()
	g.boss=Catalog.create(95,Vector2(200,70));timer.start(g.boss,5)
	g.scroll_speed=0;g.scroll_target=0
	g.enemy_beams=Beams.sample(g.boss,Catalog.definition(95).beam_profiles[0],3)
	timer.elapsed=174.99;g.invulnerability_seconds=999
	g._play_boss_music("boss01")
	g.audio.sync(false,false)
	g._tick(Vector2.ZERO,false,false,false)
	check(timer.triggered and is_equal_approx(g.audio.fade_remaining,2),"timeout starts BGM fade immediately")
	var tails:Array=g.enemy_beams.filter(func(b):return b.get("retiring",false))
	check(tails.size()==2 and tails.all(func(b):return not b.damaging and b.visual_width==5),"old stage5 beams lose collision immediately and start shrink from5px")
	check(Muzzle.emitters(tails).is_empty(),"retiring beams do not spawn new charge particles")
	check(g.enemy_beams.filter(func(b):return b.name=="timeout_aim").size()==1,"single red warning replaces stage5 normal beam")
	g._tick(Vector2.ZERO,false,false,false,0.1)
	tails=g.enemy_beams.filter(func(b):return b.get("retiring",false))
	check(tails.size()==2 and absf(tails[0].visual_width-3)<0.001,"stage5 old beams narrow through3px after100ms")
	timer.retirement_age=0.1999
	check(timer.retirement_segments()[0].visual_width<1.001,"old beam reaches1px before removal")
	g._tick(Vector2.ZERO,false,false,false,0.1)
	check(g.enemy_beams.all(func(b):return b.name=="timeout_aim"),"old stage5 body laser stays suppressed after shrink")
	g.audio.advance_music_fade(0.8)
	check(absf(g.audio.music_gain-0.5)<0.001 and g.music.playing,"music reaches half amplitude at1second")
	g.audio.sync(false,false)
	check(g.music.volume_db< -13.9 and g.music.volume_db> -14.1,"ordinary audio sync preserves fade gain")
	g.audio.sync(false,true);g.audio.advance_music_fade(0.5)
	check(absf(g.audio.fade_remaining-1)<0.001,"pause freezes fade with simulation")
	g.audio.sync(true,false);g.audio.advance_music_fade(0.25)
	check(g.music.volume_db== -80,"mute stays effective during fade")
	g.audio.sync(false,false);g.audio.advance_music_fade(0.75)
	check(not g.music.playing and g.audio.music_gain==0,"BGM stops after full2seconds")
	g._play_music("bgm02");g.audio.sync(false,false)
	check(g.music.playing and g.audio.music_gain==1 and g.music.volume_db== -8,"next music starts at normal volume")
	timer.elapsed=178
	g.enemy_beams=timer.advance(g.player,0)
	var held:Dictionary=g.enemy_beams[0]
	g.hp=100;g.invulnerability_seconds=0
	# Place cockpit on the single active beam.
	g.player=g.enemy_beams[0].origin+(g.enemy_beams[0].end-g.enemy_beams[0].origin).normalized()*100-Pilot.COCKPIT
	Actions.resolve_enemy_beams(g)
	check(g.hp<100,"single15px beam uses shared damage pipeline")
	g._damage_boss(10000)
	check(timer.remaining()==-1 and g.enemy_beams.is_empty() and timer.retiring.is_empty() and not Beams.alive(held),"boss defeat clears all timeout and retiring hazards")
	check(g.explosions.is_empty(),"no reaper actors or explosions remain")
	g._load_stage(1);g.events=[];g.supply_director.schedule.clear()
	check(not timer.triggered and timer.owner.is_empty(),"next stage resets deadline trigger")
	g.boss=Catalog.create(91,Vector2(200,80));timer.start(g.boss,1);g.flow.state="paused"
	g._tick(Vector2.ZERO,false,false,false,10)
	check(timer.remaining()==75,"pause still freezes boss deadline")
	g.audio.stop_all();await create_timer(0.2).timeout;g.queue_free();await process_frame;await create_timer(0.2).timeout
	print("RESULT: %d checks, %d failures"%[checks,failures]);quit(0 if failures==0 else 1)
