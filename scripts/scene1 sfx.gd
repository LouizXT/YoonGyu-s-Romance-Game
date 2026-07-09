extends Node

# 인스펙터 창에 나타날 효과음 주머니들
@export var click_sound : AudioStream
@export var text_beep : AudioStream
@export var paper_sound : AudioStream

# 버튼을 누르거나 대화가 넘어가면 이 함수들을 호출하세요.
func play_click():
    if click_sound:
        SoundManager.play_sfx(click_sound)

func play_text_beep():
    if text_beep:
        SoundManager.play_sfx(text_beep)