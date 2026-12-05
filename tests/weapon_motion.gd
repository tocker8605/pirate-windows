extends SceneTree
const Weapons = preload("res://scripts/player_weapons.gd")
const Clock = preload("res://scripts/timing.gd")
const Preview = preload("res://scripts/weapon_preview.gd")
const Rng = preload("res://scripts/random.gd")
var checks := 0
var failures := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if ok: print("PASS: "+message)
	else:
		failures += 1
		push_error("FAIL: "+message)
func _initialize() -> void:
	var player := Vector2(100,400)
	var units: float = Clock.FIXED_STEP_SECONDS
	for power in [3,4]:
		var spread: Array = Weapons.volley(player,1,power)
		var straight: Array = Weapons.volley(player,2,power)
		var higher: Array = Weapons.volley(player,1,5)
		check(spread[0].pos.x==higher[0].pos.x and spread[1].pos.x==higher[1].pos.x,"power%d wide ports match the higher-power spread origins"%power)
		check(spread[1].pos.x-spread[0].pos.x==30 and absf(straight[0].pos.x-straight[1].pos.x)==12,"power%d spread origins are2.5times the straight weapon gap"%power)
	var peaks: Array = [[0],[0],[-20,20],[-20,20],[-25,0,25],[-25,0,25],[-30,-10,10,30]]
	for power in range(1,8):
		var shots: Array = Weapons.volley(player,3,power,Preview.DemoRandom.new())
		check(shots.size()==peaks[power-1].size(),"type3 preserves requested lane count at each power")
		for i in range(shots.size()):
			var shot: Dictionary=shots[i]
			var peak: float=peaks[power-1][i]
			var launch: Vector2=shot.launch_pos
			check(float(shot.get("fan_peak",0))==peak,"power-specific maximum spread matches authored offsets")
			for distance in [0.0,50.0,250.0,450.0]:
				var probe:Dictionary=shot.duplicate(true)
				probe.pos.y=launch.y-distance
				Weapons.advance(probe,Vector2(-900,400),0)
				var expected:float=0 if distance==0 or distance==250 else peak if distance==50 else -peak
				check(is_equal_approx(probe.pos.x,launch.x+expected),"launch50px peak250px return and outgoing slope match exact waypoints")
			var left:Dictionary=shot.duplicate(true)
			var right:Dictionary=shot.duplicate(true)
			var random_before:int=Rng.state
			for tick in range(90):
				Weapons.advance(left,Vector2(-900,400),units)
				Weapons.advance(right,Vector2(900,400),units)
				check(left.pos==right.pos,"moving pilot X cannot steer fired shots")
				if peak==0:check(left.pos.x==launch.x,"single and middle lanes have zero horizontal velocity")
			check(Rng.state==random_before,"trajectory updates consume no random values")
			var beyond:Dictionary=shot.duplicate(true);beyond.pos.y=launch.y-300
			Weapons.advance(beyond,player,0)
			var before:Vector2=beyond.pos
			Weapons.advance(beyond,player,units)
			check(is_equal_approx(beyond.pos.x-before.x,(before.y-beyond.pos.y)*-peak/200),"outgoing slope continues without turning at250px")
	for power in range(1,8):
		var new_rng=Preview.DemoRandom.new()
		var original_rng=Preview.DemoRandom.new()
		Weapons.volley(player,3,power,new_rng)
		if power>=3:
			for i in range(Weapons.volley_count(power)):
				original_rng.between(0,8 if power<=4 else (12 if power<=6 else 16))
				if power>=5: original_rng.between(0,1 if power<=6 else 2)
		check(new_rng.rng.state==original_rng.rng.state,"type3 power%d preserves original random draw count/order despite separated lanes"%power)
	var a = {"kind":4,"pos":Vector2(111,400)}
	var b: Dictionary = a.duplicate()
	var first: float = a.pos.y
	Weapons.advance(a,Vector2(0,400),units)
	Weapons.advance(b,Vector2(200,400),units)
	check(a.pos.x==111 and b.pos.x==111 and a.pos.y==b.pos.y,"single type3 shot has no horizontal tracking")
	var early: float = first-a.pos.y
	for i in range(35): Weapons.advance(a,player,units)
	var before: float = a.pos.y
	Weapons.advance(a,player,units)
	check(before-a.pos.y>early*2,"type3 accelerates vertically after launch")
	a = {"kind":4,"pos":Vector2(111,400)}
	b = a.duplicate()
	Weapons.advance(a,Vector2(100,400),units)
	Weapons.advance(b,Vector2(100,450),units)
	check(b.pos.y<a.pos.y and a.pos.x==b.pos.x,"pilot Y still determines the intended vertical acceleration")
	var preview = Preview.new()
	Rng.state = 0x50000
	for weapon in range(1,4):
		for power in [4,7]:
			var paths: Array = preview.trajectory_paths(weapon,power)
			var actual: Array = Weapons.volley(Vector2.ZERO,weapon,power,Preview.DemoRandom.new())
			var matches: bool = paths.size()==actual.size()
			for i in range(actual.size()):
				matches = matches and paths[i].points.size()==Preview.TRACE_TICKS+1
				for tick in range(Preview.TRACE_TICKS): Weapons.advance(actual[i],Vector2.ZERO,units)
				matches = matches and paths[i].points[-1].distance_to(actual[i].pos+Vector2(15,12))<0.001
			check(matches,"type%d power%d legend uses the real native-tick trajectory"%[weapon,power])
	check(Rng.state==0x50000,"all trajectory legends preserve gameplay RNG state")
	for i in range(20): preview.trajectory_paths(3,7)
	check(preview.path_cache.size()==6,"legend paths are cached rather than simulated every draw")
	check(Preview.displayed_power(0.3)==4 and Preview.displayed_power(2.8)==7,"large legend alternates power4 and7 examples")
	for weapon in [2]:
		var straight: bool = true
		for path in preview.trajectory_paths(weapon):
			for point in path.points: straight = straight and is_equal_approx(point.x,path.points[0].x)
		check(straight,"type%d legend has genuinely vertical lanes"%weapon)
	var moving: bool = false
	for path in preview.trajectory_paths(3): moving = moving or absf(path.points[-1].x-path.points[0].x)>5
	check(moving,"type3 legend demonstrates spread then crossing")

	var accel_points: PackedVector2Array = preview.trajectory_paths(3)[0].points
	check(accel_points[0].y-accel_points[6].y<accel_points[30].y-accel_points[36].y,"equal-time legend dots visibly separate as type3 accelerates")
	print("RESULT: %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)
