extends ParallaxBackground # 또는 루트 노드의 타입

# 인스펙터 창에서 음악 파일을 고를 수 있게 변수 노출
@export var scene_music : AudioStream 

func _ready():
    # 씬이 열리자마자 SoundManager에게 음악 재생 요청
    if scene_music:
        SoundManager.play_music(scene_music)