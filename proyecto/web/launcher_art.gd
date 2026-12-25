extends SceneTree
## Use the same art as HomeCards, without downloading full print files on first visit.
func _initialize():
	var output = OS.get_cmdline_user_args()[0]
	var images = [
		["assets/estetica_v014/valle.png", "valle", 1334],
		["assets/logo_color.png", "aamix", 960],
		["assets/estetica/sobre_cerrado.png", "sobre", 340],
		["imagenes/119.jpg", "tormenta", 320],
		["imagenes/100.jpg", "restos", 320],
	]
	for entry in images:
		var image = Image.load_from_file("res://" + entry[0])
		if image == null or image.is_empty():
			push_error("Missing web artwork: " + entry[0])
			quit(1)
			return
		if entry[1] == "sobre":
			# Match PackArt.FRAME at the original closed pack's double resolution.
			image = image.get_region(Rect2i(280, 160, 1420, 2080))
		elif image.detect_alpha() != Image.ALPHA_NONE:
			image = image.get_region(image.get_used_rect())
		var width = int(entry[2])
		image.resize(width, roundi(float(width) * image.get_height() / image.get_width()), Image.INTERPOLATE_LANCZOS)
		var path = output.path_join(entry[1] + ".webp")
		if image.save_webp(path, true, 0.9) != OK:
			push_error("Cannot export " + path)
			quit(1)
			return
	print(JSON.stringify({"web_art": {"checks": images.size(), "failures": []}}))
	quit()
