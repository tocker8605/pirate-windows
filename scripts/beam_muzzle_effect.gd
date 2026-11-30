extends RefCounted
## Beam visuals only. Clocks are local; particles, budget and randomness belong to the shared pool.
const Geometry=preload("res://scripts/entity_geometry.gd")
const Attacks=preload("res://scripts/beam_attack.gd")
const Style=preload("res://scripts/beam_style.gd")
enum Stage { CHARGE=1, FIRING=2 }
const FIRING_PERIOD: float=0.05
var clocks: Dictionary={}
func reset() -> void:clocks.clear()
static func emitters(segments: Array) -> Array:
	var groups: Dictionary={}
	for beam in segments:
		if not Attacks.alive(beam) or beam.get("retiring",false):continue
		var key: String="%s:%s:%s"%[beam.source.get("kind",0),beam.source.get("entity_id",-1),beam.name]
		if not groups.has(key):
			groups[key]={"key":key,
				"origin":beam.origin,
				"color":beam.color,
				"stage":Stage.FIRING if beam.damaging else Stage.CHARGE,
				"directions":[],
				"charge_scale":float(beam.get("charge_scale",1)),
				"surrounding_scale":float(beam.get("surrounding_scale",beam.get("charge_scale",1))),
				"source":beam.source,
				"firing_core_scale":float(beam.get("firing_core_scale",1)),
				"outline_width":float(beam.get("muzzle_outline_width",0)),
				"inner_color":Style.inner_color(beam),
				"particles_outside_core":bool(beam.get("particles_outside_core",false)),
				"custom_palette":beam.has("bright_color"),
				"bright_color":beam.get("bright_color",Color.TRANSPARENT),
				"edge_color":beam.get("edge_color",Color.TRANSPARENT)}
		groups[key].directions.append((beam.end-beam.origin).normalized())
	return groups.values()
## Existing particles live around a moving muzzle, never at its old world position.
static func follow_sources(pool) -> void:
	pool.particles=pool.particles.filter(func(p):return not p.has("beam_owner") or p.beam_owner.get("hp",0)>0)
	for part in pool.particles:
		if not part.has("beam_owner"):continue
		var origin: Vector2=Geometry.world_point(part.beam_owner,part.beam_local_origin)
		var offset: Vector2=origin-part.beam_anchor_origin
		var previous: Vector2=part.get("previous_pos",part.p)
		part.p+=offset
		part.previous_pos=previous+offset
		part.beam_anchor_origin=origin
func advance(segments: Array,seconds: float,pool) -> void:
	follow_sources(pool)
	var next_clocks: Dictionary={}
	for muzzle in emitters(segments):
		var stage: int=muzzle.stage
		var key: String=muzzle.key+":"+str(stage)
		var strength: float=1.0 if stage==Stage.FIRING else float(muzzle.charge_scale)
		var surrounding: float=float(muzzle.surrounding_scale)
		var period: float=FIRING_PERIOD if stage==Stage.FIRING else 0.08/sqrt(surrounding)
		var elapsed: float=float(clocks.get(key,0))+seconds
		if not clocks.has(key) or elapsed>=period-0.00000003:
			elapsed=fposmod(elapsed,period) if clocks.has(key) else 0
			var emission_start: int=pool.particles.size()
			_emit_core(pool,muzzle,stage,strength,surrounding)
			_emit_surrounding(pool,muzzle,stage,surrounding)
			_attach_particles(pool,muzzle,emission_start)
		next_clocks[key]=elapsed
	clocks=next_clocks
func _emit_core(pool,muzzle: Dictionary,stage: int,strength: float,surrounding: float) -> void:
	var color: Color=muzzle.color
	var start: int=pool.particles.size()
	var size: float=Style.firing_core_size(float(muzzle.firing_core_scale)) if stage==Stage.FIRING else minf(6.0,4.5*strength)
	_particle(pool,muzzle.origin,Vector2.ZERO,6,size,Style.core_color(color,stage==Stage.FIRING),stage,true,strength,surrounding)
	if pool.particles.size()>start and stage==Stage.FIRING:
		pool.particles[-1].enemy_beam_inner_color=muzzle.inner_color
	if pool.particles.size()>start and stage==Stage.FIRING and muzzle.custom_palette:
		pool.particles[-1].color=muzzle.bright_color
		pool.particles[-1].enemy_beam_uniform_core=true
	if pool.particles.size()>start and stage==Stage.FIRING and float(muzzle.outline_width)>0:
		pool.particles[-1].enemy_beam_outline_width=float(muzzle.outline_width)
		pool.particles[-1].enemy_beam_outline_color=muzzle.edge_color if muzzle.custom_palette else color.darkened(0.3)
func _emit_surrounding(pool,muzzle: Dictionary,stage: int,surrounding: float) -> void:
	var color: Color=muzzle.color
	var firing_palette: bool=stage==Stage.FIRING and muzzle.custom_palette
	var radial_color: Color=muzzle.edge_color if firing_palette else color.lightened(0.3)
	var forward_color: Color=muzzle.edge_color if firing_palette else color
	for i in range(ceili((3 if stage==Stage.FIRING else 2)*surrounding)):
		var radial: Vector2=Vector2.from_angle(pool.rng.randf()*TAU)
		var clearance: float=Style.core_radius(Style.firing_core_size(float(muzzle.firing_core_scale))) if stage==Stage.FIRING and muzzle.particles_outside_core else 0
		var origin: Vector2=muzzle.origin+radial*(clearance+(pool.rng.randf_range(1,3)*surrounding if stage==Stage.FIRING else pool.rng.randf_range(9,14)*surrounding))
		var velocity: Vector2=radial*pool.rng.randf_range(1,2.2)*surrounding if stage==Stage.FIRING else -radial*pool.rng.randf_range(1.3,1.9)*surrounding
		_particle(pool,origin,velocity,pool.rng.randf_range(5,8),1.5*sqrt(surrounding) if stage==Stage.FIRING else 0.9*sqrt(surrounding),radial_color,stage)
	if stage==Stage.FIRING:
		for direction in muzzle.directions:
			_particle(pool,muzzle.origin,direction*pool.rng.randf_range(1.6,2.5)+direction.orthogonal()*pool.rng.randf_range(-0.3,0.3),pool.rng.randf_range(5,7),1.5,forward_color,stage)
static func _attach_particles(pool,muzzle: Dictionary,emission_start: int) -> void:
	var local_origin: Vector2=Geometry.local_point(muzzle.source,muzzle.origin)
	for index in range(emission_start,pool.particles.size()):
		var part: Dictionary=pool.particles[index]
		part.beam_owner=muzzle.source
		part.beam_local_origin=local_origin
		part.beam_anchor_origin=muzzle.origin
func _particle(pool,pos: Vector2,velocity: Vector2,life: float,size: float,color: Color,stage: int,core: bool = false,charge_strength: float = 1,surrounding_scale: float = 1) -> void:
	var before: int=pool.particles.size()
	pool.emit(pos,velocity,life,size,color)
	if pool.particles.size()==before:return
	pool.particles[-1].enemy_beam_effect=true
	pool.particles[-1].enemy_beam_source=true
	pool.particles[-1].enemy_beam_stage=stage
	if core:
		pool.particles[-1].enemy_beam_core=true
		pool.particles[-1].halo_scale=1.6
		if charge_strength>1:pool.particles[-1].enemy_beam_charge_strength=charge_strength
		if surrounding_scale>1:pool.particles[-1].enemy_beam_ring_scale=surrounding_scale

static func draw_cores(canvas: Node2D,cores: Array,fraction: float) -> void:
	for part in cores:
		var t: float=part.age/part.life
		var p: Vector2=part.get("previous_pos",part.p).lerp(part.p,fraction)
		var opacity: float=1-smoothstep(0.5,1.0,t) if part.enemy_beam_stage==Stage.FIRING else (1-t)*0.7
		var radius: float=Style.core_radius(part.size,t)
		var ring_scale: float=float(part.get("enemy_beam_ring_scale",1))
		if ring_scale>1:
			var ring_radius: float=Style.core_radius(4.5*ring_scale,t)*(2.2-t)
			canvas.draw_circle(p,ring_radius,Color(part.color,opacity*0.55),false,1.5,true)
		if part.get("enemy_beam_charge_strength",1)>1:
			canvas.draw_circle(p,radius*0.5,Color(1,0.85,0.85,opacity),true,-1,true)
		var outline: float=float(part.get("enemy_beam_outline_width",0))
		if outline>0:
			canvas.draw_circle(p,radius,Color(part.enemy_beam_outline_color,opacity),true,-1,true)
		canvas.draw_circle(p,maxf(0,radius-outline),Color(part.color,opacity),true,-1,true)
		if part.enemy_beam_stage==Stage.FIRING and not part.get("enemy_beam_uniform_core",false):canvas.draw_circle(p,radius*0.55,Color(part.get("enemy_beam_inner_color",Style.HOT_CORE_COLOR),opacity),true,-1,true)
