extends Node

var bgm_player: AudioStreamPlayer
var fade_layer: CanvasLayer
var color_rect: ColorRect
## 다음 대사 씬을 대본의 이 제목부터 시작시킨다 (예: 10-2 → 10 의 "choices"). 한 번 쓰면 비운다.
var next_start_title: String = ""
var bgm_volume_tween: Tween

const SILENT_DB: float = -80.0
const SFX_TWEEN_META: StringName = &"sfx_tween"

func _ready():
	# 1. 배경음악 플레이어 설정
	bgm_player = AudioStreamPlayer.new()
	bgm_player.volume_db = linear_to_db(0.5) # 기본 볼륨 50%
	add_child(bgm_player)
	bgm_player.finished.connect(bgm_player.play) # 무한 반복

	# 2. 화면 페이드용 레이어 설정
	fade_layer = CanvasLayer.new()
	fade_layer.layer = 128
	add_child(fade_layer)

	color_rect = ColorRect.new()
	color_rect.color = Color(0, 0, 0, 0) # 투명 시작
	color_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(color_rect)

# 배경음악 재생
func play_music(music_stream: AudioStream):
	if bgm_player.stream == music_stream and bgm_player.playing:
		return
	bgm_player.stream = music_stream
	bgm_player.play()

# 배경음악 볼륨 조절 (페이드 기능 포함)
# linear_to_db(0.0)은 -inf라서 트윈 중간값이 NaN이 된다. 무음은 -80dB로 대신한다.
func set_bgm_volume(linear_volume: float, duration: float = 0.0):
	var target_db = maxf(linear_to_db(linear_volume), SILENT_DB)

	# 이전 볼륨 트윈이 남아 있으면 멈춘다. (씬이 바뀌어도 살아 있어서 새 페이드를 덮어쓴다)
	if bgm_volume_tween and bgm_volume_tween.is_valid():
		bgm_volume_tween.kill()

	if duration > 0:
		bgm_volume_tween = create_tween()
		bgm_volume_tween.tween_property(bgm_player, "volume_db", target_db, duration)
	else:
		bgm_player.volume_db = target_db

# [수정됨] 효과음 재생 (볼륨 조절 기능 추가됨)
# volume 인자의 기본값은 0.2 (20%)입니다.
func play_sfx(sfx_stream: AudioStream, fade_time: float = 1.0, volume: float = 0.2):
	var sfx_player = AudioStreamPlayer.new()
	add_child(sfx_player)
	sfx_player.stream = sfx_stream
	sfx_player.bus = "SFX"
	
	# 시작은 무음
	sfx_player.volume_db = -80.0
	sfx_player.play()
	
	var tween = create_tween()
	# 전달받은 volume을 데시벨로 변환
	var target_db = linear_to_db(volume)
	
	# 소리 길이에 따른 페이드 시간 안전장치
	var duration = sfx_stream.get_length()
	var actual_fade = min(fade_time, duration / 2.5)
	
	# [페이드인]
	tween.tween_property(sfx_player, "volume_db", target_db, actual_fade)
	
	var stay_time = duration - (actual_fade * 2.0)
	if stay_time > 0:
		tween.tween_interval(stay_time)
		# [페이드아웃]
		tween.tween_property(sfx_player, "volume_db", -80.0, actual_fade)
	
	tween.finished.connect(sfx_player.queue_free)
	sfx_player.set_meta(SFX_TWEEN_META, tween) # fade_out_sfx()가 이 트윈을 멈출 수 있게 보관

# 재생 중인 효과음을 모두 서서히 줄이고 끝낸다 (예: 선택지에서 BGM과 함께 페이드아웃)
func fade_out_sfx(duration: float = 1.0):
	for child in get_children():
		if not (child is AudioStreamPlayer) or child == bgm_player or not child.has_meta(SFX_TWEEN_META):
			continue
		# play_sfx()의 페이드인·유지·페이드아웃 트윈을 멈추고, 지금 볼륨에서 무음까지 줄인다
		var old_tween: Tween = child.get_meta(SFX_TWEEN_META)
		if old_tween and old_tween.is_valid():
			old_tween.kill()
		var fade_tween := create_tween()
		fade_tween.tween_property(child, "volume_db", SILENT_DB, duration)
		fade_tween.finished.connect(child.queue_free)
		child.set_meta(SFX_TWEEN_META, fade_tween)

# 씬 전환 (페이드 효과)
func change_scene_with_fade(scene_path: String):
	if color_rect.color.a > 0:
		return

	# 페이드 아웃 (화면 어두워짐)
	var tween = create_tween()
	tween.tween_property(color_rect, "color:a", 1.0, 0.5)
	
	await tween.finished
	get_tree().change_scene_to_file(scene_path)

	# 페이드 인 (화면 밝아짐)
	var fade_in_tween = create_tween()
	fade_in_tween.tween_property(color_rect, "color:a", 0.0, 0.5)

# 대사 씬이 시작할 대본 제목을 돌려준다. next_start_title 이 있으면 그것을 쓰고 비운다.
func take_start_title(default_title: String) -> String:
	var title := next_start_title if next_start_title != "" else default_title
	next_start_title = ""
	return title
