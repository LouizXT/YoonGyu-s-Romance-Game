extends SceneTree
## 본편 씬 공용 배경음악 스크립트(#86) 헤드리스 테스트.
##
## 실행: godot --headless --path . --script tests/test_scene_music.gd
## 하나라도 실패하면 종료 코드 1로 끝난다.
##
## 1. 본편 씬 19개의 루트가 모두 scene_music.gd 를 쓴다.
## 2. 씬을 열면 그 씬의 곡이 나온다. 곡이 없는 씬은 앞의 곡이 이어진다 (어느 씬에 곡이 없는지는 씬의 값을 읽어 판단한다).
## 3. 볼륨 복원: volume_restore_time 이 있는 씬(4-1, 4-2)은 줄어든 볼륨을 기본 볼륨으로 되돌리고, 없는 씬은 건드리지 않는다.
##    불러오기(reset_audio)를 거치지 않고 씬을 직접 연다.
## 4. 오디오 버스(#87): BGM·SFX 버스가 있고 배경음악·효과음이 각각 그 버스로 나간다.
## 5. 평일·주말·엔딩·타이틀(#87): 씬 9 음악이 나오는 상태에서 열면 각 씬에 지정된 곡으로 바뀐다.
##    곡 이름은 적지 않는다 (나중에 곡을 바꿔도 깨지지 않게 씬에 지정된 값을 읽어 비교한다).

const SaveSandbox = preload("res://tests/save_sandbox.gd")
const MUSIC_SCRIPT_PATH: String = "res://scripts/scene_music.gd"
const MAIN_SCENES: Array = [
	"scene1", "scene2", "scene3", "scene4", "scene4-1", "scene4-2", "scene5", "scene6", "scene7",
	"scene8", "scene8-1", "scene8-2", "scene9", "scene9-1", "scene9-2", "scene10", "scene10-1", "scene10-2", "scene11",
]
const STAGE_SCENES: Array = ["weekday_loop", "weekend", "ending", "title"]
const RESTORE_SCENES: Array = ["scene4-1", "scene4-2"]
const CHECKPOINT_WAIT_SEC: float = 3.0
const RESTORE_WAIT_SEC: float = 1.2
const VOLUME_TOLERANCE_DB: float = 0.5

var _failures: int = 0
var _checks: int = 0
var _sound: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 씬을 열면 자동 저장이 되므로 테스트 전용 저장 폴더를 쓴다 (#79)
	SaveSandbox.use(self, "scene_music")
	_sound = root.get_node("SoundManager")
	_test_scripts()
	await _test_music()
	await _test_volume()
	_test_buses()
	await _test_stage_music()
	_finish()


func _scene_path(name: String) -> String:
	return "res://scenes/%s.tscn" % name


## 씬을 트리에 올려 _ready 를 실행시킨다. 호출한 쪽이 _close 로 치운다.
func _open(name: String) -> Node:
	var inst: Node = (load(_scene_path(name)) as PackedScene).instantiate()
	root.add_child(inst)
	await process_frame
	return inst


func _close(inst: Node) -> void:
	inst.queue_free()
	await process_frame


# --- 1. 공용 스크립트 ---

func _test_scripts() -> void:
	print("[본편 씬 19개: 공용 배경음악 스크립트]")
	_check(MAIN_SCENES.size() == 19, "검사할 씬이 19개 (%d개)" % MAIN_SCENES.size())
	for name in MAIN_SCENES:
		var inst: Node = (load(_scene_path(name)) as PackedScene).instantiate()
		var script: Script = inst.get_script()
		_check(script != null and script.resource_path == MUSIC_SCRIPT_PATH, "%s: 루트가 scene_music.gd 를 쓴다" % name)
		inst.free()


# --- 2. 음악 ---

func _test_music() -> void:
	print("[씬을 열면 곡이 나온다]")
	_sound.bgm_player.stop()
	_sound.bgm_player.stream = null
	var previous: AudioStream = null
	for name in MAIN_SCENES:
		var packed: PackedScene = load(_scene_path(name))
		var probe: Node = packed.instantiate()
		var music: AudioStream = probe.scene_music
		probe.free()
		var inst: Node = await _open(name)
		if music != null:
			_check(_sound.bgm_player.stream == music and _sound.bgm_player.playing, "%s: 이 씬의 곡이 재생된다" % name)
			previous = music
		else:
			_check(_sound.bgm_player.stream == previous, "%s: 곡이 없는 씬이라 앞의 곡이 이어진다" % name)
		await _close(inst)


# --- 3. 볼륨 복원 ---

func _test_volume() -> void:
	print("[볼륨 복원]")
	var default_db: float = linear_to_db(_sound.DEFAULT_BGM_VOLUME)
	for name in RESTORE_SCENES:
		_sound.set_bgm_volume(0.0)
		var inst: Node = await _open(name)
		_check(inst.volume_restore_time > 0.0, "%s: volume_restore_time 이 0보다 크다 (%s)" % [name, inst.volume_restore_time])
		await create_timer(inst.volume_restore_time + RESTORE_WAIT_SEC).timeout
		var db: float = _sound.bgm_player.volume_db
		_check(absf(db - default_db) < VOLUME_TOLERANCE_DB, "%s: 볼륨 0 에서 기본 볼륨으로 돌아온다 (%.1f dB, 기본 %.1f dB)" % [name, db, default_db])
		await _close(inst)
	# volume_restore_time 이 없는 씬은 볼륨을 건드리지 않는다
	_sound.set_bgm_volume(0.0)
	var plain: Node = await _open("scene4")
	_check(plain.volume_restore_time == 0.0, "scene4: volume_restore_time 이 0이다")
	await create_timer(RESTORE_WAIT_SEC).timeout
	_check(_sound.bgm_player.volume_db < linear_to_db(0.01), "scene4: 볼륨을 되돌리지 않는다 (%.1f dB)" % _sound.bgm_player.volume_db)
	await _close(plain)
	_sound.set_bgm_volume(_sound.DEFAULT_BGM_VOLUME)


# --- 4. 오디오 버스 ---

func _test_buses() -> void:
	print("[오디오 버스]")
	for bus_name in ["BGM", "SFX"]:
		var index: int = AudioServer.get_bus_index(bus_name)
		_check(index > 0, "%s 버스 번호가 0보다 크다 (%d)" % [bus_name, index])
		if index > 0:
			_check(is_zero_approx(AudioServer.get_bus_volume_db(index)), "%s 버스 볼륨이 0dB 다 (%.1f dB)" % [bus_name, AudioServer.get_bus_volume_db(index)])
	_check(_sound.bgm_player.bus == &"BGM", "bgm_player 가 BGM 버스를 쓴다 (%s)" % _sound.bgm_player.bus)
	var before: Array = _sound.get_children()
	var sfx: AudioStream = load("res://미연시 게임 자료/배경음악, 효과음/씬1 알람 효과음.mp3")
	_sound.play_sfx(sfx)
	var made: Array = _sound.get_children().filter(func(c): return not before.has(c))
	_check(made.size() == 1 and made[0] is AudioStreamPlayer and made[0].bus == &"SFX", "play_sfx 가 만든 재생기가 SFX 버스를 쓴다")
	_sound.reset_audio() # 효과음을 치운다
	_sound.set_bgm_volume(_sound.DEFAULT_BGM_VOLUME)


# --- 5. 평일·주말·엔딩·타이틀 음악 ---

func _test_stage_music() -> void:
	print("[평일·주말·엔딩·타이틀 음악]")
	var scene9_music: AudioStream = null
	var probe9: Node = (load(_scene_path("scene9")) as PackedScene).instantiate()
	scene9_music = probe9.scene_music
	probe9.free()
	_check(scene9_music != null, "씬 9 에 곡이 지정돼 있다")
	for name in STAGE_SCENES:
		var probe: Node = (load(_scene_path(name)) as PackedScene).instantiate()
		var music: AudioStream = probe.scene_music
		probe.free()
		_check(music != null, "%s: 곡이 지정돼 있다" % name)
		_check(music != scene9_music, "%s: 씬 9 음악과 다른 곡이다" % name)
		_sound.reset_audio()
		_sound.play_music(scene9_music)
		var save_manager: Node = root.get_node("SaveManager")
		save_manager.clear_checkpoint() # 앞 씬의 체크포인트가 남아 있지 않게 한다
		var inst: Node = await _open(name)
		_check(_sound.bgm_player.stream == music and _sound.bgm_player.playing, "%s: 씬 9 음악 뒤에 열면 이 씬의 곡으로 바뀐다" % name)
		if name == "weekday_loop":
			# 첫 체크포인트는 페이드 인(0.6초)이 끝난 뒤에 남는다
			var waited: float = 0.0
			while not save_manager.has_checkpoint() and waited < CHECKPOINT_WAIT_SEC:
				await create_timer(0.1).timeout
				waited += 0.1
			var checkpoint: Dictionary = save_manager.get_checkpoint()
			_check(checkpoint.get("music", "") == music.resource_path, "평일의 첫 체크포인트에 평일 곡이 기록된다 (%s)" % checkpoint.get("music", ""))
		await _close(inst)
	# 타이틀 곡이 이미 나오는 중이면 처음부터 다시 시작하지 않는다
	var title_probe: Node = (load(_scene_path("title")) as PackedScene).instantiate()
	var title_music: AudioStream = title_probe.scene_music
	title_probe.free()
	_sound.reset_audio()
	_sound.play_music(title_music)
	_sound.bgm_player.seek(2.0)
	var title: Node = await _open("title")
	_check(_sound.bgm_player.get_playback_position() >= 1.5, "타이틀 곡이 이미 나오는 중이면 처음부터 다시 시작하지 않는다 (%.2f초)" % _sound.bgm_player.get_playback_position())
	await _close(title)
	_sound.reset_audio()


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  ok   - " + message)
	else:
		_failures += 1
		printerr("  FAIL - " + message)


func _finish() -> void:
	await SaveSandbox.cleanup(self)
	_sound.bgm_player.stop()
	print("")
	if _failures == 0:
		print("PASS: %d개 검사 모두 통과" % _checks)
	else:
		printerr("FAIL: %d개 검사 중 %d개 실패" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
