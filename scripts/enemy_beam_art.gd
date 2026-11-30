extends RefCounted
## Thin solid telegraphs and visual width envelopes. No particle spawning or simulation changes.
const Style=preload("res://scripts/beam_style.gd")
const Beams=preload("res://scripts/beam_attack.gd")
static func draw(canvas: Node2D,segments: Array) -> void:
	for beam in segments:
		if not Beams.alive(beam):continue
		var color: Color=beam.color
		if not beam.damaging:
			canvas.draw_line(beam.origin,beam.end,Color(color,0.7),beam.visual_width,true)
		else:
			var widths: Vector2=Style.layer_widths(beam)
			var outer_color: Color=Style.outer_color(beam)
			var inner_color: Color=Style.inner_color(beam)
			canvas.draw_line(beam.origin,beam.end,outer_color,widths.y,true)
			canvas.draw_line(beam.origin,beam.end,inner_color,widths.x,true)

## Reopen the bright beam channel after the circular muzzle outline is drawn.
static func draw_muzzle_openings(canvas: Node2D,segments: Array) -> void:
	for beam in segments:
		if not Beams.alive(beam) or not beam.damaging:continue
		if not beam.get("joined_muzzle",false):continue
		var direction: Vector2=beam.end-beam.origin
		var radius: float=Style.core_radius(Style.firing_core_size(float(beam.get("firing_core_scale",1))))+1
		var end: Vector2=beam.origin+direction.limit_length(radius)
		var inner_color: Color=Style.inner_color(beam)
		canvas.draw_line(beam.origin,end,inner_color,Style.layer_widths(beam).x,true)
