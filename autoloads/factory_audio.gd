extends Node
var _player: AudioStreamPlayer
var _ambient: AudioStreamPlayer
var _sounds: Dictionary = {}

func _ready() -> void:
	_player = AudioStreamPlayer.new()
	add_child(_player)
	_ambient = AudioStreamPlayer.new()
	_ambient.volume_db = -32
	add_child(_ambient)
	if DisplayServer.get_name() == "headless":
		return
	var wave: AudioStreamWAV = _tone(65, 1.0, 0.12)
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wave.loop_end = 22050
	_ambient.stream = wave
	_ambient.play()
	GameState.settings_changed.connect(refresh)
	GameState.timing_resolved.connect(func(_index: int, success: bool) -> void: play(660 if success else 180))
	OrderManager.order_dispatched.connect(func(_reward: float) -> void: play(880))

func _tone(hz: float, duration: float, volume: float) -> AudioStreamWAV:
	var bytes: PackedByteArray = PackedByteArray()
	var samples: int = int(22050 * duration)
	bytes.resize(samples * 2)
	for sample in range(samples):
		var envelope: float = minf(1, float(samples - sample) / 1000.0) * minf(1, float(sample) / 200.0)
		var value: int = int(sin(TAU * hz * sample / 22050.0) * volume * envelope * 32767)
		bytes.encode_s16(sample * 2, value)
	var wave: AudioStreamWAV = AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 22050
	wave.data = bytes
	return wave

func play(hz: float = 440) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if GameState.settings.sound:
		if not _sounds.has(hz):
			_sounds[hz] = _tone(hz, 0.14, 0.25)
		_player.stop()
		_player.stream = _sounds[hz]
		_player.play()
	if GameState.settings.haptics and OS.get_name() == "Android":
		Input.vibrate_handheld(20)

func refresh() -> void:
	_ambient.stream_paused = not GameState.settings.ambience or not EconomyManager.enabled

func _exit_tree() -> void:
	_player.stop()
	_ambient.stop()
	_player.stream = null
	_ambient.stream = null
	_sounds.clear()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_ambient.stream_paused = true
	elif what == NOTIFICATION_APPLICATION_RESUMED and _ambient:
		refresh()
