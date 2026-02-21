# 문제가 된 씬의 스크립트 파일 내용
extends ParallaxBackground

@export var scene_music: AudioStream

func _ready():
	if scene_music:
		SoundManager.play_music(scene_music)