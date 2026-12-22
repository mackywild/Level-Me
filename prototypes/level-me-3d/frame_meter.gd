extends Label
## Wall time between rendered frames. No network or persistent device identifiers.
const WINDOW_US := 30_000_000
var samples := PackedInt64Array()
var start := 0
var previous := 0
var low := false

func restart(reduced: bool) -> void:
	low = reduced
	samples.clear()
	start = 0
	previous = 0
	text = "Measuring 30s…"

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		restart(low)

func completed() -> bool:
	return start != 0 and previous - start >= WINDOW_US

func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	if start != 0 and previous - start < WINDOW_US:
		text = "%s   %d FPS    %ds / 30s" % ["LOW" if low else "FULL", Engine.get_frames_per_second(), (previous - start) / 1000000.0]

func _ready() -> void:
	RenderingServer.frame_post_draw.connect(record)

func record() -> void:
	if not is_visible_in_tree():
		return
	sample(Time.get_ticks_usec())

func sample(now: int) -> void:
	if start == 0:
		start = now
		previous = now
		return
	if completed():
		return
	samples.append(now - previous)
	previous = now
	if now - start >= WINDOW_US:
		samples.sort()
		var avg := samples.size() * 1000000.0 / (now - start)
		var p95 := samples[ceili(samples.size() * 0.95) - 1] / 1000.0
		text = "%s   %.1f FPS avg   p95 %.1f ms" % ["LOW" if low else "FULL", avg, p95]
		if DisplayServer.get_name() != "headless":
			print("ST01_PERF ", OS.get_model_name(), " ", DisplayServer.window_get_size(), " ", text)
