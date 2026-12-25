extends AudioStreamPlayer

const Binding := preload("res://player/restraint.gd")
const Kind := Binding.Kind
enum MaterialType { LEATHER, ROPE, METAL, TAPE, RUBBER, FABRIC, CLASP, DEVICE, WOOD }

const Tension := preload("res://factory/audio/rope-leather-tension.mp3")

# Equipping and pulling have separate players so a
# completed fitting cannot swallow the first damage tick in the same frame.
const Sounds := {
	MaterialType.WOOD: [preload("res://factory/audio/gear/wood_fit.wav"), preload("res://factory/audio/gear/wood_strain.wav")],
	MaterialType.LEATHER: [Tension, Tension],
	MaterialType.ROPE: [Tension, Tension],
	MaterialType.METAL: [preload("res://factory/audio/gear/metal_fit.wav"), preload("res://factory/audio/gear/metal_strain.wav")],
	MaterialType.TAPE: [preload("res://factory/audio/gear/tape_fit.wav"), preload("res://factory/audio/gear/tape_strain.wav")],
	MaterialType.RUBBER: [preload("res://factory/audio/gear/rubber_fit.wav"), preload("res://factory/audio/gear/rubber_strain.wav")],
	MaterialType.FABRIC: [preload("res://factory/audio/gear/fabric_fit.wav"), preload("res://factory/audio/gear/fabric_strain.wav")],
	MaterialType.CLASP: [preload("res://factory/audio/gear/clasp_fit.wav"), preload("res://factory/audio/gear/clasp_strain.wav")],
	MaterialType.DEVICE: [preload("res://factory/audio/gear/device_fit.wav"), preload("res://factory/audio/gear/device_strain.wav")],
}

var fitting := AudioStreamPlayer.new()
var last_fit := -1
var last_effort := -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bus = preload("res://factory/audio_mix.gd").route(&"Effects")
	fitting.bus = bus
	add_child(fitting)

static func material_for(item: Binding) -> MaterialType:
	if item.is_tape or item.kind == Kind.X_GAG: return MaterialType.TAPE
	match item.kind:
		Kind.LATEX_SUIT, Kind.LATEX_SUIT_II, Kind.PLUG_CORE, Kind.MOUTH_PLUG, Kind.BALL_GAG:
			return MaterialType.RUBBER
		Kind.ANKLE_STOCKS:
			return MaterialType.WOOD
		Kind.CLOTH_WAD, Kind.CLOTH_GAG:
			return MaterialType.FABRIC
		Kind.FINGER_CUFFS, Kind.TOE_CUFFS, Kind.BIT_GAG, Kind.OPENER, Kind.ANAL_HOOK:
			return MaterialType.CLASP
		Kind.VIBRATION_EGG, Kind.WAND, Kind.INSERT_WAND, Kind.BEADS:
			return MaterialType.DEVICE
	if item.kind in Binding.RINGS: return MaterialType.CLASP
	match item.family:
		Binding.Family.CUFF: return MaterialType.METAL
		Binding.Family.ROPE: return MaterialType.ROPE
	return MaterialType.LEATHER

func _play_cue(channel: AudioStreamPlayer, sample: AudioStream, gain_db: float) -> void:
	if channel.stream != sample:
		channel.stream = sample
		# The original recording peaks around -22 dBFS before gain.
		channel.volume_db = 11.0 if sample == Tension else gain_db
		channel.max_polyphony = 2 if sample == Tension else 1
	channel.play()

func on_equipped(item: Binding) -> void:
	var frame := Engine.get_process_frames()
	if frame == last_fit: return
	last_fit = frame
	_play_cue(fitting, Sounds[material_for(item)][0], -9.0)

func on_tension(item: Binding, continuing := false) -> void:
	var frame := Engine.get_process_frames()
	if frame == last_effort: return
	var sample: AudioStream = Sounds[material_for(item)][1]
	if continuing and playing and stream == sample: return
	last_effort = frame
	_play_cue(self, sample, -10.0)
