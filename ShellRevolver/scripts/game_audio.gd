extends Node

const CUES := {
	"tap": "res://assets/audio/menu_tap.wav",
	"swap": "res://assets/audio/cup_slide.wav",
	"pick": "res://assets/audio/pick_bell.wav",
	"live": "res://assets/audio/live_reveal.wav",
	"dud": "res://assets/audio/dud_reveal.wav",
	"misfire": "res://assets/audio/misfire.wav",
	"strike": "res://assets/audio/duel_strike.wav",
}

var muted := false
var voices: Dictionary[String, AudioStreamPlayer] = {}

func _ready() -> void:
	for cue: String in CUES:
		var voice := AudioStreamPlayer.new()
		voice.stream = load(CUES[cue])
		voice.max_polyphony = 2
		voice.volume_db = -4.0
		add_child(voice)
		voices[cue] = voice

func play(cue: String) -> void:
	if not muted:
		voices[cue].play()

func toggle_mute() -> void:
	muted = not muted
	if muted:
		stop_all()

func stop_all() -> void:
	for voice in voices.values():
		voice.stop()

func _exit_tree() -> void:
	stop_all()
