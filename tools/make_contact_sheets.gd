extends SceneTree
## Stitches sets of 4 PNGs into 1920x1080 2x2 contact sheets (960x540 per frame).
## Usage: godot --headless --path . --script tools/make_contact_sheets.gd -- <out.png> <tl.png> <tr.png> <bl.png> <br.png>

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 5:
		push_error("Usage: -- <out.png> <tl.png> <tr.png> <bl.png> <br.png>")
		quit(1)
		return
	var out_path: String = args[0]
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGBA8)
	var offsets := [Vector2i(0, 0), Vector2i(960, 0), Vector2i(0, 540), Vector2i(960, 540)]
	for i in 4:
		var src_path: String = args[i + 1]
		var img := Image.new()
		var err := img.load(src_path)
		if err != OK:
			push_error("Failed to load %s" % src_path)
			quit(2)
			return
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		img.resize(960, 540, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(img, Rect2i(0, 0, 960, 540), offsets[i])
	var save_err := sheet.save_png(out_path)
	if save_err != OK:
		push_error("Failed to save %s" % out_path)
		quit(3)
		return
	print("SAVED_SHEET %s (1920x1080)" % out_path)
	quit(0)
