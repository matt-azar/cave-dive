class_name ContactSound
extends Node
## Scraping and knocking of suit and gear on rock. Sounds come from tools/make_sounds.py.

var diver: Diver
var _scrape := AudioStreamPlayer.new()
var _knock := AudioStreamPlayer.new()
var _level := 0.0
var _last_bump := 0.0


func _init(target: Diver) -> void:
	diver = target


func _ready() -> void:
	var loop: AudioStreamWAV = preload("res://sounds/scrape.wav").duplicate()
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = int(loop.get_length() * loop.mix_rate)
	_scrape.stream = loop
	_scrape.volume_db = -80.0
	_knock.stream = preload("res://sounds/knock.wav")
	add_child(_scrape)
	add_child(_knock)
	_scrape.play()


func _process(delta: float) -> void:
	_level = lerpf(_level, clampf(diver.contact.scrape / 45.0, 0.0, 1.0), 1.0 - exp(-10.0 * delta))
	_scrape.volume_db = linear_to_db(maxf(_level * 0.8, 0.0001))
	_scrape.pitch_scale = 0.75 + 0.4 * _level
	if diver.bump > _last_bump + 0.02:
		_knock.volume_db = linear_to_db(clampf(diver.bump * 2.0, 0.05, 1.0))
		_knock.pitch_scale = randf_range(0.85, 1.1)
		_knock.play()
	_last_bump = diver.bump
