extends SceneTree


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		push_error("Usage: -- <input.png> <output.png>")
		quit(1)
		return

	var image := Image.load_from_file(args[0])
	if image.is_empty():
		push_error("Could not load input image")
		quit(1)
		return
	image.convert(Image.FORMAT_RGBA8)
	var key := image.get_pixel(0, 0)

	for y in image.get_height():
		for x in image.get_width():
			var color := image.get_pixel(x, y)
			var distance := sqrt(
				pow(key.r - color.r, 2.0)
				+ pow(key.g - color.g, 2.0)
				+ pow(key.b - color.b, 2.0)
			)
			color.a = smoothstep(0.16, 0.42, distance)
			if color.a < 0.98:
				var neutral := maxf(color.g, minf(color.r, color.b))
				color.r = lerpf(neutral, color.r, color.a)
				color.b = lerpf(neutral, color.b, color.a)
			image.set_pixel(x, y, color)

	var error := image.save_png(args[1])
	print(
		"Alpha samples: ",
		image.get_pixel(0, 0).a, ", ",
		image.get_pixel(image.get_width() / 2, 12).a, ", ",
		image.get_pixel(12, image.get_height() / 2).a
	)
	quit(0 if error == OK else 1)
