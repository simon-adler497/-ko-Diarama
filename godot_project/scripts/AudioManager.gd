extends Node

## Klassenzimmertauglicher Audio-Manager (Autoload: AudioMgr).
## - Dezente Startlautstärke
## - Ein-Klick-Stummschaltung (persisiert in user://audio_settings.cfg)
## - Getrennte Regler für Klick-/Signal-Sounds, Tiergeräusche (bei Klick) und Natur-Ambiente-Loops

signal mute_changed(is_muted: bool)

const SETTINGS_PATH := "user://audio_settings.cfg"

var muted: bool = false
var sfx_volume: float = 0.45       # 0.0 .. 1.0
var animal_volume: float = 0.38    # 0.0 .. 1.0 (standardmäßig angenehm leise)
var ambient_volume: float = 0.35   # 0.0 .. 1.0

var _sfx_player: AudioStreamPlayer
var _animal_player: AudioStreamPlayer
var _ambient_player: AudioStreamPlayer
var _sfx_cache: Dictionary = {}
var _animal_cache: Dictionary = {}
var _current_ambient_path: String = ""

const SPECIES_SOUND_MAP := {
	"gras_klee": "plant",
	"wildblumen": "plant",
	"feldhase": "hare",
	"feldmaus": "rodent",
	"fuchs": "fox_marten",
	"maeusebussard": "raptor",
	"waldbuesche": "plant",
	"eicheln": "plant",
	"reh": "deer",
	"wildschwein": "boar",
	"wolf": "wolf",
	"luchs": "lynx",
	"parkgruen": "plant",
	"essensreste": "plant",
	"stadttaube": "pigeon",
	"wanderratte": "rodent",
	"wanderfalke": "raptor",
	"steinmarder": "fox_marten",
	"algen": "plant",
	"wasserpflanzen": "plant",
	"wasserfloh": "daphnia",
	"rotauge": "fish",
	"hecht": "pike",
	"graureiher": "heron",
}


func _ready() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "SfxPlayer"
	add_child(_sfx_player)

	_animal_player = AudioStreamPlayer.new()
	_animal_player.name = "AnimalPlayer"
	add_child(_animal_player)

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "AmbientPlayer"
	add_child(_ambient_player)
	_ambient_player.finished.connect(_on_ambient_finished)

	_load_settings()
	_preload_sfx()
	_apply_volumes()


func _preload_sfx() -> void:
	var sounds := {
		"click": "res://assets/audio/ui_click.wav",
		"pop": "res://assets/audio/animal_pop.wav",
		"prediction": "res://assets/audio/prediction_chime.wav",
		"event": "res://assets/audio/event_alert.wav",
		"success": "res://assets/audio/success_jingle.wav",
		"hint": "res://assets/audio/soft_hint.wav",
	}
	for key in sounds.keys():
		var path: String = sounds[key]
		if ResourceLoader.exists(path):
			_sfx_cache[key] = load(path)

	var animal_sounds := {
		"raptor": "res://assets/audio/sfx_raptor.wav",
		"pigeon": "res://assets/audio/sfx_pigeon.wav",
		"heron": "res://assets/audio/sfx_heron.wav",
		"rodent": "res://assets/audio/sfx_rodent.wav",
		"hare": "res://assets/audio/sfx_hare.wav",
		"fox_marten": "res://assets/audio/sfx_fox_marten.wav",
		"wolf": "res://assets/audio/sfx_wolf.wav",
		"lynx": "res://assets/audio/sfx_lynx.wav",
		"deer": "res://assets/audio/sfx_deer.wav",
		"boar": "res://assets/audio/sfx_boar.wav",
		"fish": "res://assets/audio/sfx_fish.wav",
		"pike": "res://assets/audio/sfx_pike.wav",
		"daphnia": "res://assets/audio/sfx_daphnia.wav",
		"plant": "res://assets/audio/sfx_plant.wav",
	}
	for key in animal_sounds.keys():
		var path: String = animal_sounds[key]
		if ResourceLoader.exists(path):
			_animal_cache[key] = load(path)


func play_sfx(key: String) -> void:
	if muted or sfx_volume <= 0.01:
		return
	if not _sfx_cache.has(key):
		return
	_sfx_player.stream = _sfx_cache[key]
	_sfx_player.volume_db = linear_to_db(sfx_volume * 0.78)
	_sfx_player.play()


func play_animal_sound(species_id: String) -> void:
	if muted or animal_volume <= 0.01:
		return
	var sound_key: String = str(SPECIES_SOUND_MAP.get(species_id, ""))
	if not sound_key.is_empty() and _animal_cache.has(sound_key):
		_animal_player.stream = _animal_cache[sound_key]
		_animal_player.volume_db = linear_to_db(animal_volume * 0.75)
		_animal_player.play()
	else:
		play_sfx("pop")


func play_ambient(path: String) -> void:
	if path == _current_ambient_path and _ambient_player.playing:
		return
	_current_ambient_path = path
	if path.is_empty() or not ResourceLoader.exists(path):
		_ambient_player.stop()
		return
	var stream: AudioStream = load(path)
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
	_ambient_player.stream = stream
	_apply_volumes()
	if not muted and ambient_volume > 0.01:
		_ambient_player.play()


func stop_ambient() -> void:
	_current_ambient_path = ""
	_ambient_player.stop()


func _on_ambient_finished() -> void:
	if not muted and ambient_volume > 0.01 and _ambient_player.stream != null and not _current_ambient_path.is_empty():
		_ambient_player.play()


func set_muted(value: bool) -> void:
	muted = value
	_apply_volumes()
	if muted:
		_ambient_player.stop()
		_animal_player.stop()
	elif not _current_ambient_path.is_empty() and ambient_volume > 0.01 and not _ambient_player.playing:
		_ambient_player.play()
	_save_settings()
	emit_signal("mute_changed", muted)


func toggle_mute() -> void:
	set_muted(not muted)


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()
	_save_settings()


func set_animal_volume(v: float) -> void:
	animal_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()
	_save_settings()


func set_ambient_volume(v: float) -> void:
	ambient_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()
	if ambient_volume <= 0.01:
		_ambient_player.stop()
	elif not muted and not _current_ambient_path.is_empty() and not _ambient_player.playing:
		_ambient_player.play()
	_save_settings()


func _apply_volumes() -> void:
	if _sfx_player:
		_sfx_player.volume_db = -80.0 if (muted or sfx_volume <= 0.01) else linear_to_db(sfx_volume * 0.78)
	if _animal_player:
		_animal_player.volume_db = -80.0 if (muted or animal_volume <= 0.01) else linear_to_db(animal_volume * 0.75)
	if _ambient_player:
		_ambient_player.volume_db = -80.0 if (muted or ambient_volume <= 0.01) else linear_to_db(ambient_volume * 0.85)


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "muted", muted)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "animal_volume", animal_volume)
	cfg.set_value("audio", "ambient_volume", ambient_volume)
	cfg.save(SETTINGS_PATH)


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		muted = bool(cfg.get_value("audio", "muted", false))
		sfx_volume = float(cfg.get_value("audio", "sfx_volume", 0.45))
		animal_volume = float(cfg.get_value("audio", "animal_volume", 0.38))
		ambient_volume = float(cfg.get_value("audio", "ambient_volume", 0.35))
