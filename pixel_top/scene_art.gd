extends RefCounted

const Options := preload("res://factory/display_options.gd")
const ROOT := "res://pixel_top/"

# The title screen selects the art before instantiating either game mode.
static func texture(original: String) -> Texture2D:
	if Options.foundry:
		return load(ROOT + "foundry/" + original.get_file().get_basename() + ".png")
	return load(ROOT + original)

static func model(filename: String) -> String:
	var classic := ROOT + "models/classic/" + filename
	if not Options.foundry and ResourceLoader.exists(classic): return classic
	return ROOT + "models/" + filename
