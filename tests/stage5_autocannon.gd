extends SceneTree
const Catalog=preload("res://scripts/enemy_catalog.gd")
const Ground=preload("res://scripts/ground_turret.gd")
const Fire=preload("res://scripts/enemy_fire.gd")
var checks:int=0
var failures:int=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures+=1;push_error("FAIL: "+message)
func _initialize()->void:
	for side in [-1,1]:
		var boss:Dictionary=Catalog.create(95,Vector2(200,70));boss.hp=1200
		var turret:Dictionary=Catalog.create(145,Vector2(175+side*60,215))
		Ground.initialize(turret,0,true,boss)
		check(is_equal_approx(rad_to_deg(turret.ground_angle),75*side),"left starts at minus75 and right at plus75 from six oclock")
		for waypoint in [[0,75],[1.5,0],[3,-75],[4.5,0],[6,75],[12,75]]:
			check(is_equal_approx(rad_to_deg(Ground.rotation_angle(turret,waypoint[0])),waypoint[1]*side),"mirrored six-second sweep passes exact endpoints and midpoint")
		var volleys:int=0
		for frame in range(360):
			var shots:Array=Fire.advance(turret,1.0/60,Vector2(0,400),boss)
			check(absf(rad_to_deg(turret.ground_angle))<=75.00001,"autocannon never leaves its75degree sweep range")
			check(is_equal_approx(turret.ground_angle,Ground.rotation_angle(turret,(frame+1)/60.0)),"pose uses wall-clock rotation time")
			if not shots.is_empty():
				volleys+=1
				var expected:Vector2=Vector2.DOWN.rotated(deg_to_rad(75*side*cos(TAU*volleys*0.18/6)))
				check(shots.size()==2 and shots.all(func(s):return s.kind==1 and s.velocity.distance_to(expected*210)<0.001),"parallel bullets follow barrel angle at exact firing time")
		check(volleys==33 and is_equal_approx(rad_to_deg(turret.ground_angle),75*side),"full round trip takes six seconds with unchanged180ms firing cadence")
		var coarse:Dictionary=Catalog.create(145,turret.pos);Ground.initialize(coarse,0,true,boss)
		check(Fire.advance(coarse,6,Vector2.ZERO,boss).size()==66,"coarse update retains all33twin volleys")
		boss.hp=1201
		var closed:Dictionary=Catalog.create(145,turret.pos);Ground.initialize(closed,0,false,boss)
		check(Fire.advance(closed,3,Vector2.ZERO,boss).is_empty() and closed.ground_rotation_age==0,"closed hatches neither fire nor advance sweep")
	for kind in [51,146]:
		var actor:Dictionary=Catalog.create(kind,Vector2(100,200))
		var boss:Dictionary=Catalog.create(95,Vector2(200,70));boss.hp=1200
		Ground.initialize(actor,0,true,boss)
		var period:float=Catalog.definition(kind).ground_turret.rotation.period_seconds
		check(is_equal_approx(Ground.rotation_angle(actor,period)-Ground.rotation_angle(actor,0),TAU),"ordinary autocannon and energy turret keep continuous rotation")
	for invalid in [null,[-75],[75,-75],[0,0],["bad",75]]:
		var doc:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Catalog.PATH))
		doc.entities["145"].ground_turret.rotation.sweep_degrees=invalid
		check(not Catalog.validate_document(doc).is_empty(),"invalid turret sweep ranges rejected")
	print("RESULT: %d checks, %d failures"%[checks,failures]);quit(0 if failures==0 else 1)
