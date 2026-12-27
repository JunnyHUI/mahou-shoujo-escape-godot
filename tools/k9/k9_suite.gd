extends SceneTree

func finish_suite() -> void:
	if is_instance_valid(current_scene) and not current_scene.is_queued_for_deletion():
		current_scene.queue_free()
	# Drain deferred frees and pending audio callbacks even under fixed FPS.
	await process_frame
	var deadline := Time.get_ticks_msec() + 250
	while Time.get_ticks_msec() < deadline:
		OS.delay_msec(5)
		await process_frame
	print("K9 CLEANUP PASS")
	quit()
