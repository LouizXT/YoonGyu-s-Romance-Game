extends ParallaxBackground

@export var scene_music: AudioStream

func _ready():
	if scene_music:
		SoundManager.play_music(scene_music)
		SoundManager.set_bgm_volume(0.5, 0.8)