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
	for side in [192,512]:
		var glyph=Image.load_from_file("res://assets/aamix_a_white.png")
		glyph=glyph.get_region(glyph.get_used_rect())
		var scale=float(side)*0.68/maxi(glyph.get_width(),glyph.get_height())
		glyph.resize(roundi(glyph.get_width()*scale),roundi(glyph.get_height()*scale),Image.INTERPOLATE_LANCZOS)
		glyph.convert(Image.FORMAT_RGBA8)
		var icon=Image.create(side,side,false,Image.FORMAT_RGBA8)
		icon.fill(Color("10241c"))
		icon.blend_rect(glyph,Rect2i(Vector2i.ZERO,glyph.get_size()),(icon.get_size()-glyph.get_size())/2)
		if icon.save_png(output.path_join("app-%d.png"%side))!=OK:
			quit(1)
			return
	print(JSON.stringify({"web_art": {"checks": images.size()+2, "failures": []}}))
	quit()
