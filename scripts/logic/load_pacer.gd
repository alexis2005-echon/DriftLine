class_name LoadPacer
extends RefCounted
## SYS-10: spreads the build of a race over many frames, so the loading screen keeps moving. The builders call
## `if LoadPacer.due(): await LoadPacer.frame()` inside their long loops and `LoadPacer.at(share, text)` between stages.
## With no active pacer (tests, tools, soak runs) nothing ever waits and every build stays one plain synchronous call.

signal progressed(share: float, text: String)

const BUDGET_MS := 28          # work done before the screen gets a frame (about 30 fps on a 60 Hz phone)

static var active: LoadPacer

var longest_ms := 0            # longest stretch without a frame
var _t0 := 0


## Starts pacing. Call stop() when the build is done.
static func start() -> LoadPacer:
	active = LoadPacer.new()
	active._t0 = Time.get_ticks_msec()
	return active


static func stop() -> void:
	active = null


static func due() -> bool:
	return active != null and Time.get_ticks_msec() - active._t0 >= BUDGET_MS


static func frame() -> void:
	var p := active
	p.longest_ms = maxi(p.longest_ms, Time.get_ticks_msec() - p._t0)
	await (Engine.get_main_loop() as SceneTree).process_frame
	p._t0 = Time.get_ticks_msec()


## The build has reached `share` (0..1) and goes on with `text`.
static func at(share: float, text: String) -> void:
	if active != null:
		active.progressed.emit(share, text)
