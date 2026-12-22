extends ParallaxBackground
## 본편 씬 공용 배경음악 스크립트 (#86). 씬이 열리면 scene_music 을 재생한다.

## 이 씬에서 틀 배경음악. 비워 두면 앞 씬의 음악이 이어진다.
@export var scene_music: AudioStream
## 0보다 크면 이 시간(초)에 걸쳐 배경음악 볼륨을 기본 볼륨으로 되돌린다. 씬 4 선택지가 줄인 볼륨을 되살리는 용도.
@export var volume_restore_time: float = 0.0


func _ready() -> void:
	if not scene_music:
		return
	SoundManager.play_music(scene_music)
	if volume_restore_time > 0.0:
		SoundManager.set_bgm_volume(SoundManager.DEFAULT_BGM_VOLUME, volume_restore_time)
