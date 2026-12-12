extends SceneTree
const Catalog=preload("res://scripts/enemy_catalog.gd")
const Boss=preload("res://scripts/boss.gd")
const Rng=preload("res://scripts/random.gd")
const Pilot=preload("res://scripts/pilot_geometry.gd")
var checks: int=0
var failures: int=0
func check(ok: bool,message: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+message)
func _initialize() -> void:
	var centre: Dictionary=Catalog.create(113,Vector2.ZERO)
	var owner: Dictionary=Catalog.create(92,Vector2(200,80))
	var player:=Vector2(50,400)
	var random_before: int=Rng.state
	check(Boss.advance(owner,[centre],0.599,player).is_empty(),"chest waits complete600ms")
	var shots: Array=Boss.advance(owner,[centre],0.001,player)
	check(shots.size()==5,"central part enables five-shot fan")
	for i in range(shots.size()):
		var shot: Dictionary=shots[i]
		var expected: Vector2=(player+Pilot.COCKPIT-Vector2(200,128)).normalized().rotated(deg_to_rad(-16+i*8))*250
		check(shot.pos==Vector2(200,128) and shot.kind==5,"small pink orbs originate at chest")
		check(shot.velocity.distance_to(expected)<0.0001,"fan uses muzzle-to-cockpit aim and exact eight-degree spacing")
		check(is_equal_approx(shot.velocity.length(),250),"every ray has250px/s speed")
	check(Rng.state==random_before,"aimed fan consumes no gameplay randomness")
	check(Boss.advance(owner,[centre],0.599,player).is_empty(),"second volley waits full600ms")
	check(Boss.advance(owner,[centre],0.001,player).size()==5,"second volley fires at1.2seconds")
	check(Boss.advance(owner,[centre],0.6,player).is_empty(),"fan stops at exclusive1.8second edge")
	check(Boss.advance(owner,[centre],4.2,player).is_empty(),"fan rests until six-second cycle ends")
	check(Boss.advance(owner,[centre],0.6,player).size()==5,"six-second cycle resumes at next full interval")
	centre.hp=0
	shots=Boss.advance(owner,[centre],0.3,player)
	check(not shots.is_empty() and shots.all(func(s):return s.pos.x!=200),"dead central part immediately stops chest fan and enables only existing side enrage")
	shots=Boss.advance(Catalog.create(92,Vector2(200,80)),[],6.5,player)
	check(shots.all(func(s):return s.pos.x!=200),"missing centre never allows fan even during next window")
	centre.hp=400
	var fine: Dictionary=Catalog.create(92,Vector2(200,80))
	var fine_shots: Array=[]
	for tick in range(720):fine_shots.append_array(Boss.advance(fine,[centre],1.0/60,player))
	var coarse: Array=Boss.advance(Catalog.create(92,Vector2(200,80)),[centre],12,player)
	check(fine_shots.size()==coarse.size() and fine_shots.size()>0,"frame subdivision preserves firing windows and volley count")
	for i in range(mini(fine_shots.size(),coarse.size())):check(fine_shots[i]==coarse[i],"fine and coarse simulation produce identical trajectories")
	var second: Dictionary=Catalog.create(92,Vector2(200,80))
	check(Boss.advance(second,[centre],0.599,player).is_empty(),"each boss owns an independent timer")
	var enraged: Dictionary=Catalog.create(92,Vector2(200,80))
	check(Boss.advance(enraged,[],0.089,player).is_empty(),"omnidirectional pair waits full90ms")
	var pair: Array=Boss.advance(enraged,[],0.001,player)
	check(pair.size()==2 and pair[0].pos==Vector2(170,140) and pair[1].pos==Vector2(230,140),"enrage uses minus30 and plus30 chest muzzles")
	var quadrants: Array=[false,false,false,false]
	Rng.state=0x50000
	for sample in range(200):
		var saved: int=Rng.state
		var expected: Array=[Vector2.from_angle(TAU*Rng.next_value())*80,Vector2.from_angle(TAU*Rng.next_value())*80]
		var after: int=Rng.state
		Rng.state=saved
		pair=Boss.emit(enraged,"enrage",Vector2(sample*2,450))
		for i in range(2):
			check(pair[i].kind==5 and is_equal_approx(pair[i].velocity.length(),80),"pink orb maintains fixed80px/s speed")
			check(pair[i].velocity.distance_to(expected[i])<0.001,"each muzzle independently samples a uniform full-circle direction")
			quadrants[(1 if pair[i].velocity.x<0 else 0)+(2 if pair[i].velocity.y<0 else 0)]=true
		check(Rng.state==after,"full-circle pair consumes one random angle per bullet")
	check(quadrants.all(func(seen):return seen),"random shots cover all four quadrants")
	check(Boss.advance(Catalog.create(92,Vector2.ZERO),[],0.9,player).size()==20,"enrage retains ten paired volleys per900ms")
	var doc: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Catalog.PATH))
	doc.entities["92"].fire_channels[1].part_id=999
	check(not Catalog.validate_document(doc).is_empty(),"part_alive rejects unknown reference")
	print("RESULT: %d checks, %d failures"%[checks,failures]);quit(0 if failures==0 else 1)
