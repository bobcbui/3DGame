extends "res://tests/estate_combat_lan_checks.gd"
## Run both peers with the same four arguments as estate_combat_lan_checks.
## Use a fresh shared test folder, one headless peer and one graphical peer
## with --disable-vsync. Leave --fixed-fps off to measure real elapsed time.
## Set ESTATE_BENCH_WARM=1 for both peers to drain terrain queues before combat.
var warm := OS.get_environment("ESTATE_BENCH_WARM") == "1"
var last := 0
var samples := PackedInt64Array()
var pending := 0

func sync(tag: String) -> void:
	if tag == "pair":
		if warm:
			var start := Time.get_ticks_msec()
			await wait_until(func(): return game.estate.stream.queue.is_empty(),"terrain streaming",50000)
			print("ESTATE_STREAM ",role," remaining_ms=",Time.get_ticks_msec()-start)
		await frames(60)
	await super.sync(tag)
	if not _pictures: return
	if tag == "recording":
		pending = game.estate.stream.queue.size()
		last = Time.get_ticks_usec()
		process_frame.connect(_measure)
	elif tag == "exit":
		process_frame.disconnect(_measure)
		var count := samples.size()
		verify(count > 0,"render timings")
		if count == 0: return
		samples.sort()
		var total := 0
		for elapsed in samples: total += elapsed
		print("ESTATE_PARTY_BENCH ",role," screen=",root.size," viewport=",game.viewport.size,
			" warm=",warm," pending=",pending," -> ",game.estate.stream.queue.size(),
			" frames=",count," seconds=",total*.000001," fps=",count*1000000./total,
			" p50_ms=",samples[count/2]*.001," p95_ms=",samples[floori(count*.95)]*.001)

func _measure() -> void:
	var now := Time.get_ticks_usec()
	samples.append(now-last)
	last = now

# Framebuffer readback and JPEG encoding distort timing.
func snap(_title: String, _delay := .0) -> void:
	pass
