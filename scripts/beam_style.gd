extends RefCounted
## Shared beam palette and muzzle dimensions for line and particle rendering.
const FIRING_CORE_SIZE: float=12
const CORE_RADIUS_SCALE: float=0.8
const CORE_RADIUS_DECAY: float=0.12
const HOT_CORE_COLOR: Color=Color(0.95,0.99,1)

static func firing_core_size(scale: float = 1) -> float:
	return FIRING_CORE_SIZE*scale
static func core_radius(size: float,age_ratio: float = 0) -> float:
	return size*(CORE_RADIUS_SCALE-CORE_RADIUS_DECAY*age_ratio)
static func inner_color(beam: Dictionary) -> Color:
	if beam.has("bright_color"):return beam.bright_color
	if beam.get("joined_muzzle",false):return HOT_CORE_COLOR
	return core_color(beam.color,true).lightened(0.65)
static func outer_color(beam: Dictionary) -> Color:
	return beam.get("edge_color",core_color(beam.color,true))
static func core_color(base: Color,active: bool) -> Color:
	return base.lightened(0.75 if active else 0.25)

## Return bright core/outer widths; the normal beam keeps its existing two-line style.
static func layer_widths(beam: Dictionary) -> Vector2:
	if not beam.has("bright_width"):return Vector2(minf(1.5,beam.visual_width),beam.visual_width)
	var total: float=float(beam.bright_width)+2*float(beam.edge_width)
	var progress: float=clampf((float(beam.visual_width)-1)/maxf(0.000001,float(beam.width)-1),0,1)
	var outer: float=lerpf(1,total,progress)
	return Vector2(outer*float(beam.bright_width)/total,outer)
