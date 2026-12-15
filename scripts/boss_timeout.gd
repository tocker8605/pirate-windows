extends RefCounted
## Boss-owned deadline and directly aimed beam; rendering, music and effects stay outside.
const Catalog=preload("res://scripts/enemy_catalog.gd")
const Beams=preload("res://scripts/beam_attack.gd")
const Profile=preload("res://scripts/beam_profile.gd")
const Geometry=preload("res://scripts/entity_geometry.gd")
const Pilot=preload("res://scripts/pilot_geometry.gd")
const SETTINGS_PATH: String="res://data/boss_timeout.json"
const EPSILON: float=0.0000001
var settings: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
var owner: Dictionary={}
var elapsed: float=0
var limit: float=0
var finished: bool=false
var triggered: bool=false
var beam_profile: Dictionary={}
var retiring: Array=[]
var retirement_age: float=0
func reset() -> void:
	owner={};elapsed=0;limit=0;finished=false;triggered=false
	retiring.clear();retirement_age=0
func start(boss: Dictionary,stage: int) -> void:
	reset();owner=boss
	limit=float(settings.seconds_by_stage[stage-1])
	var spec: Dictionary=Catalog.definition(95).beam_attacks[0].duplicate(true)
	var definition: Dictionary=Catalog.for_actor(owner)
	var center: Vector2=Geometry.sprite_center(owner,definition)-Vector2(owner.pos)
	var uv: Array=settings.get("origin_uv_by_stage",{}).get(str(stage),[])
	if not uv.is_empty():center=Geometry.image_point(definition,Vector2.ZERO,Vector2(uv[0],uv[1]),Geometry.sprite_native_size(definition))
	spec.name="timeout_aim";spec.gate="immediate"
	spec.origin=[center.x,center.y]
	spec.color=settings.beam_color;spec.continuous=true;spec.surrounding_scale=1
	spec.width=float(settings.beam_width)
	spec.beams=[{"from_degrees":0,"to_degrees":0}]
	spec.erase("health_phases")
	beam_profile=Profile.prepare(spec)
func visible() -> bool:
	return not finished and not owner.is_empty() and owner.get("hp",0)>0
func seconds_left() -> int:
	return maxi(0,ceili(limit-elapsed-EPSILON))
func remaining() -> int:
	return seconds_left() if visible() else -1
func advance(player: Vector2,seconds: float) -> Array:
	if not visible():return []
	elapsed+=seconds
	if elapsed+EPSILON<limit:return []
	if triggered:retirement_age+=seconds
	triggered=true
	var age: float=maxf(0,elapsed-limit)
	var result: Array=Beams.sample(owner,beam_profile,age)
	for beam in result:
		var heading: Vector2=(player+Pilot.COCKPIT-beam.origin).normalized()
		if heading==Vector2.ZERO:heading=Vector2.DOWN
		beam.end=beam.origin+heading*float(beam_profile.length)
		if beam.damaging:
			beam.joined_muzzle=true
			beam.particles_outside_core=true
			beam.surrounding_scale=float(settings.firing_surrounding_scale)
			beam.bright_color=Color(settings.beam_inner_color)
			beam.edge_color=Color(settings.beam_outer_color)
			beam.bright_width=float(settings.beam_core_width)
			beam.edge_width=float(settings.beam_edge_width)
			beam.firing_core_scale=float(settings.firing_core_scale)
			beam.muzzle_outline_width=float(settings.muzzle_outline_width)
		if not beam.damaging:
			beam.charge_scale=float(settings.charge_scale)
			beam.surrounding_scale=float(settings.charge_scale)
	return result
func retire_existing(segments: Array) -> void:
	retiring.clear();retirement_age=0
	for beam in segments:
		if not is_same(beam.source,owner):continue
		var tail: Dictionary=beam.duplicate()
		tail.damaging=false;tail.retiring=true;tail.retire_width=float(beam.visual_width)
		retiring.append(tail)
func retirement_segments() -> Array:
	if not visible() or retirement_age+EPSILON>=float(beam_profile.width_transition_seconds):
		retiring.clear();return []
	var progress: float=smoothstep(0,float(beam_profile.width_transition_seconds),retirement_age)
	for tail in retiring:tail.visual_width=lerpf(float(tail.retire_width),float(beam_profile.telegraph_width),progress)
	return retiring
func defeat() -> void:
	finished=true
	retiring.clear()
