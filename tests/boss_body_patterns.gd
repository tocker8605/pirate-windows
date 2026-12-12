extends SceneTree
const Boss = preload("res://scripts/boss.gd")
const Catalog = preload("res://scripts/enemy_catalog.gd")
const Clock = preload("res://scripts/timing.gd")
const Rng = preload("res://scripts/random.gd")
const Pilot=preload("res://scripts/pilot_geometry.gd")
const Game = preload("res://scripts/game.gd")
var checks := 0
var failures := 0
func check(ok: bool,message: String) -> void:
	checks += 1
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error("FAIL: "+message)
func parts() -> Array:
	return [Catalog.create(131,Vector2.ZERO),Catalog.create(132,Vector2.ZERO),Catalog.create(133,Vector2.ZERO)]
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var fists: Array = [Catalog.create(101,Vector2.ZERO),Catalog.create(102,Vector2.ZERO)]
	var first: Dictionary = Catalog.create(91,Vector2(200,100))
	check(Boss.advance(first,fists,0.3).size()==2,"stage1 body fires at fullHP with both fists alive")
	first.hp = 1
	check(Boss.advance(first,fists,0.3).size()==2,"stage1 body firing is independent of itsHP")
	check(Boss.advance(first,[],0.12).size()==2,"stage1 body fires every120ms after both fists are gone")
	var normal: Dictionary = Catalog.create(91,Vector2(200,100))
	check(Boss.advance(normal,fists,0.15).is_empty(),"stage1 with fists waits the normal300ms interval")
	var left: Array = Boss.advance(normal,fists,0.15)
	var right: Array = Boss.advance(normal,fists,1.5)
	check(left.size()==2 and left[0].pos.x==193 and left[1].pos.x==207 and right.size()==10 and is_equal_approx(left[0].velocity.length(),250) and is_equal_approx(left[0].velocity.x,-left[1].velocity.x),"stage1 fires both eye ends together with mirrored250px/s sweeps")
	var slow: Dictionary = Catalog.create(91,Vector2(200,100))
	var fast: Dictionary = Catalog.create(91,Vector2(200,100))
	var slow_count := 0
	var fast_count := 0
	for i in range(360):
		slow_count += Boss.advance(slow,fists,1.0/60).size()
		fast_count += Boss.advance(fast,[],1.0/60).size()
	check(slow_count==40 and fast_count==100,"stage1 normal and enrage cadences emit40 and100 bullets over six seconds")
	var transition: Dictionary = Catalog.create(91,Vector2(200,100))
	Boss.advance(transition,fists,0.29)
	check(Boss.advance(transition,[],0.01).is_empty(),"final-fist destruction does not release accumulated normal-phase shots")
	check(Boss.advance(transition,[],0.11).size()==2,"enrage starts firing120ms after final-fist destruction")
	check(Boss.advance(Catalog.create(91,Vector2(200,100)),[fists[0]],0.15).is_empty(),"one remaining fist keeps normal body cadence")
	var b: Dictionary = Catalog.create(94,Vector2(200,100))
	var all_parts: Array = parts()
	var shots: Array = []
	for i in range(5): shots.append_array(Boss.advance(b,all_parts,1.0/60))
	check(shots.is_empty(),"paired sweep waits100ms")
	shots = Boss.advance(b,all_parts,1.0/60)
	check(shots.size()==2 and shots[0].pos==Vector2(175,150) and shots[1].pos==Vector2(225,150),"sixth native tick emits one shot from each original body port")
	check(shots[0].velocity.distance_to((Vector2(0,7))/0.03)<0.001 and shots[1].velocity.distance_to((Vector2(0,7))/0.03)<0.001 and shots[0].kind==6,"paired sweep starts downward using original energy projectile kind")
	shots = Boss.advance(b,all_parts,0.1)
	check(is_equal_approx(shots[0].velocity.angle(),deg_to_rad(80)),"left port rotates counterclockwise by10degrees")
	check(is_equal_approx(shots[1].velocity.angle(),deg_to_rad(100)),"right port rotates clockwise by10degrees")
	check(is_equal_approx(shots[0].velocity.x,-shots[1].velocity.x) and is_equal_approx(shots[0].velocity.y,shots[1].velocity.y),"opposite sweeps remain left/right symmetric")
	b = Catalog.create(94,Vector2(200,100))
	var count := 0
	for i in range(600): count += Boss.advance(b,all_parts,1.0/60).size()
	check(count==200,"ten seconds emits exactly100shots per port without global-phase jitter")
	var fresh: Dictionary = Catalog.create(94,Vector2(200,100))
	check(not fresh.has("body_sweep") and Boss.advance(fresh,all_parts,0.3).size()==6,"fresh boss has independent sweep state and large steps preserve due volleys")
	check(Boss.advance(b,[],1).filter(func(s): return s.kind==6).is_empty(),"sweep stops when all living parts are gone")
	var dead: Array = parts()
	for p in dead: p.hp = 0
	check(Boss.advance(b,dead,1).filter(func(s): return s.kind==6).is_empty(),"dead parts cannot keep the paired sweep active")
	check(Boss.advance(b,[all_parts[2]],0.1).filter(func(s): return s.kind==6).size()==2,"surviving centre core keeps the paired sweep active after both arms are destroyed")
	b.pos.y = 49
	check(Boss.advance(b,all_parts,1).is_empty(),"original body entryY gate remains")
	b.pos.y = 50
	check(Boss.advance(b,all_parts,0.05).is_empty(),"entry gate does not accumulate a delayed burst")
	b.hp = 0
	check(Boss.advance(b,all_parts,1).is_empty(),"destroyed body cannot fire a sweep")
	check(Boss.advance(Catalog.create(92,Vector2.ZERO),all_parts,1).all(func(shot): return shot.kind==5),"stage2 without its centre emits only its pink enrage orbs, never the stage4 sweep")
	b = Catalog.create(94,Vector2(200,100))
	check(Boss.advance(b,all_parts,0.01).is_empty(),"old Y-modulo body attack is removed")
	Rng.state = 0x50000
	var random_before: int = Rng.state
	Boss.advance(b,all_parts,0.1)
	check(Rng.state==random_before,"paired sweep does not disturb gameplay RNG")
	var replacement: Dictionary=Catalog.create(94,Vector2(200,100))
	for side in range(2):
		var name: String="left_replacement" if side==0 else "right_replacement"
		var channel: Dictionary=Catalog.fire_channel(94,name)
		check(is_equal_approx(channel.interval_seconds,0.1),"replacement cannon cadence is100ms")
		check(not Boss.enabled(all_parts,channel) and Boss.enabled([all_parts[1-side],all_parts[2]],channel),"each destroyed claw enables only its own replacement")
		Rng.state=0x50000
		var minimum: float=180;var maximum: float=-180
		var direct_count: int=0
		check(is_equal_approx(channel.volley.direct_aim_chance,0.05),"each shot has five-percent direct aim probability")
		for sample in range(200):
			var target: Vector2=[Vector2(50,450),Vector2(350,20),Vector2(20,120)][sample%3]
			var random_state: int=Rng.state
			var direct: bool=Rng.next_value()<0.05
			var expected_angle: float=0 if direct else lerpf(-60,60,Rng.next_value())
			var expected_state: int=Rng.state
			Rng.state=random_state
			var ray: Dictionary=Boss.emit(replacement,name,target)[0]
			var aim: Vector2=(target+Pilot.COCKPIT-ray.pos).normalized()
			var angle: float=rad_to_deg(aim.angle_to(ray.velocity))
			if direct:direct_count+=1
			check(ray.velocity.distance_to(aim.rotated(deg_to_rad(expected_angle))*240)<0.001 and Rng.state==expected_state,"direct branch aims exactly at cockpit; other shots use uniform angular spread")
			minimum=minf(minimum,angle);maximum=maxf(maximum,angle)
			check(ray.kind==5 and ray.pos==Vector2(165 if side==0 else 235,155),"replacement keeps pink orb and original muzzle")
			check(is_equal_approx(ray.velocity.length(),240) and absf(angle)<=60.0001,"random replacement direction stays within60degrees of current cockpit at constant240px/s")
		check(minimum< -55 and maximum>55 and direct_count>0 and direct_count<200,"replacement samples both sides of aimed fan and exercises the direct branch")
	var cadence_body: Dictionary=Catalog.create(94,Vector2(200,40))
	check(Boss.advance(cadence_body,[all_parts[2]],0.099).is_empty(),"replacement waits full100ms")
	check(Boss.advance(cadence_body,[all_parts[2]],0.001).size()==2,"both replacements fire at100ms")
	check(Boss.advance(cadence_body,[all_parts[2]],0.9).size()==18,"both replacements maintain ten volleys per second")
	var document: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Catalog.PATH))
	check(Catalog.validate_document(document).is_empty(),"random angle volley validates")
	for invalid in [[],[75,-75],[-75,"75"],null]:
		var changed: Dictionary=document.duplicate(true)
		changed.entities["94"].fire_channels[0].volley.angle_range_degrees=invalid
		check(not Catalog.validate_document(changed).is_empty(),"invalid random angle range is rejected")
	for invalid in [-0.1,1.1,"0.05",null]:
		var changed: Dictionary=document.duplicate(true)
		changed.entities["94"].fire_channels[0].volley.direct_aim_chance=invalid
		check(not Catalog.validate_document(changed).is_empty(),"invalid direct aim probability is rejected")
	var overlap: Vector2=replacement.pos+Vector2(-35,55)-Pilot.COCKPIT
	check(Boss.emit(replacement,"left_replacement",overlap)[0].velocity.is_finite(),"coincident cockpit and muzzle have finite fallback")
	check(Boss.advance(Catalog.create(94,Vector2(200,100)),[],0.12).size()==4,"independent final fireballs and replacement cannons remain active")
	var g = Game.new()
	g.automatic = false
	g.mute = true
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g._load_stage(4)
	g.delta_seconds = 0.03
	g.events = []
	g.boss = Catalog.create(94,Vector2(200,100))
	g.enemies.replace_all(parts())
	g.bullets.clear()
	g.clock = Clock.new()
	g.invulnerability_seconds = 300.0
	for i in range(12): g._tick(Vector2.ZERO,false,false,false,Clock.FIXED_STEP_SECONDS)
	check(g.bullets.size()==4 and g.bullets.all(func(p): return p.kind==6),"actual game integrates paired sweep every native tick instead of60ms global firing phases")
	g._load_stage(1)
	g.delta_seconds = 0.03
	g.events = []
	g.boss = Catalog.create(91,Vector2(200,100))
	g.enemies.replace_all(fists)
	g.clock = Clock.new()
	for i in range(18): g._tick(Vector2.ZERO,false,false,false,Clock.FIXED_STEP_SECONDS)
	check(g.bullets.size()==2 and g.bullets.at(0).kind==1,"actual stage1 loop fires at300ms with both fists alive")
	g.enemies.clear()
	g.bullets.clear()
	for i in range(8): g._tick(Vector2.ZERO,false,false,false,Clock.FIXED_STEP_SECONDS)
	check(g.bullets.size()==2 and g.bullets.at(0).kind==1,"actual stage1 loop switches to120ms once both fists are gone")
	print("RESULT: %d checks, %d failures"%[checks,failures])
	g.audio.stop_all()
	g.queue_free()
	await process_frame
	await create_timer(0.2).timeout
	quit(0 if failures==0 else 1)
