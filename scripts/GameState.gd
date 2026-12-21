extends Node
## 게임 진행 상태(호감도·사건 플래그·날짜와 시간대·주말 약속)를 한 곳에서 관리하는 autoload. (#52, #53, #54)
##
## 대본(.dialogue)에서는 이렇게 쓴다.
##   do GameState.add_affection("eunbyeol", 5)
##   if GameState.get_flag("met_eunbyeol")
##
## 세이브·로드는 별도 이슈에서 to_dict() / from_dict()를 이용해 붙인다.

## 호감도가 실제로 바뀌었을 때만 낸다. value는 0~100으로 제한된 새 값.
signal affection_changed(id: String, value: int)
## 플래그 값이 실제로 바뀌었을 때만 낸다.
signal flag_changed(key: String, value: Variant)
## 날짜나 시간대가 실제로 바뀌었을 때만 낸다. (#53)
signal time_changed(day: int, time_slot: int)
## 주말 약속이 실제로 바뀌었을 때만 낸다. id 는 약속 상대("" = 약속 없음), done 은 데이트를 마쳤는지. (#54)
signal appointment_changed(id: String, done: bool)

const AFFECTION_MIN: int = 0
const AFFECTION_MAX: int = 100

## 공략 대상 캐릭터 id. 대본에서도 이 문자열을 그대로 쓴다.
const EUNBYEOL: String = "eunbyeol" # 은별
const EUNWOO: String = "eunwoo" # 은우
const YUNSEO: String = "yunseo" # 윤서
## 공략 대상 목록. 민아는 포함 여부가 미정이라 넣지 않았다.
## 캐릭터를 추가할 때는 상수 하나를 만들고 이 배열에 넣기만 하면 된다.
const CHARACTER_IDS: Array[String] = [EUNBYEOL, EUNWOO, YUNSEO]
## 새 게임을 시작할 때의 호감도 (설계 문서 값, #55). 여기 없는 캐릭터는 0 에서 시작한다.
## 시작 30 이 없으면 평일 최선(+42)으로도 약속 기준 60 에 닿지 못한다.
const INITIAL_AFFECTION: Dictionary = {EUNBYEOL: 30}

## 요일 id와 화면 표시 이름. day % 7 이 이 배열의 번호다. 0 = 월요일. (#53)
const WEEKDAY_IDS: Array[String] = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]
const WEEKDAY_NAMES: Array[String] = ["월", "화", "수", "목", "금", "토", "일"]
## 평일 시간대 id와 화면 표시 이름. 평일에는 time_slot 이 이 배열의 번호다. (#53)
const TIME_SLOT_IDS: Array[String] = ["arrive", "class", "lunch", "after_school", "leave"]
const TIME_SLOT_NAMES: Array[String] = ["등교", "수업", "점심", "방과후", "하교"]
## 주말(토·일) 시간대 id와 표시 이름. 토·일에는 time_slot 이 이 배열의 번호다. (#54)
## 주말 칸은 오전·오후 2칸이고, 밤은 일요일 밤 정리처럼 고르는 칸이 아닌 시간에 쓴다.
const WEEKEND_SLOT_IDS: Array[String] = ["morning", "afternoon", "night"]
const WEEKEND_SLOT_NAMES: Array[String] = ["오전", "오후", "밤"]
## 주말이 시작되는 요일 번호. 5 = 토요일.
const FIRST_WEEKEND_DAY: int = 5

## 주말 약속 규칙 (#54, 설계 문서 「주말 콘텐츠와 데이트」).
## 약속을 걸었을 때의 결과. 대본에서도 이 상수로 분기한다.
const APPOINTMENT_ACCEPTED: String = "accepted" # 약속 성사
const APPOINTMENT_REFUSED: String = "refused" # 친구 단계 거절
const APPOINTMENT_NO_REPLY: String = "no_reply" # 읽고 답 없음
## 이 호감도 이상이면 약속 성사 (설계 문서 값).
const APPOINTMENT_MIN_AFFECTION: int = 60
## 이 호감도 이상이면 거절이라도 답장이 온다(친구 단계). 미만이면 읽고 답이 없다.
const FRIEND_MIN_AFFECTION: int = 30

## 캐릭터 id → 호감도(int). 한 번도 바뀌지 않은 캐릭터는 0으로 본다.
##
## 목록(CHARACTER_IDS)에 없는 id도 허용해서 저장한다. 조연 등 나중에 추가될
## 캐릭터 때문에 대본이 막히지 않게 하기 위해서다. 대신 오타("eunbyul" 등)를
## 알아챌 수 있도록 경고를 남긴다.
var affection: Dictionary = {}
## 플래그 키(String) → 값(Variant).
var flags: Dictionary = {}
## 게임 시작부터 센 날짜. 0 = 첫 주 월요일, 7 = 둘째 주 월요일. (#53)
var day: int = 0
## 오늘의 시간대 번호. 평일은 TIME_SLOT_IDS, 주말은 WEEKEND_SLOT_IDS 의 번호다. 0 = 등교(주말은 오전). (#53, #54)
var time_slot: int = 0
## 이번 주가 시작될 때(월요일 등교)의 호감도. 일요일 밤 정리에서 이번 주 변화를 보여 줄 때 쓴다. (#54)
## 비어 있으면 모두 0에서 시작한 것으로 본다.
var week_start_affection: Dictionary = {}
## 이번 주말 약속 상대 캐릭터 id. "" 이면 약속 없음. 한 주에 한 명이다. (#54)
var appointment: String = ""
## 약속한 데이트를 이미 했는지. (#54)
var appointment_done: bool = false


func _ready() -> void:
	# 타이틀을 거치지 않고 씬을 바로 실행(F6)해도 시작 호감도가 들어 있게 한다. (#55)
	start_new_game()


## 새 게임을 시작한다 (#55): reset() 으로 모두 비우고 시작 호감도(INITIAL_AFFECTION)를 넣는다.
## 타이틀의 게임 시작 버튼과 엔딩이 끝나 타이틀로 돌아갈 때 부른다. 시그널은 내지 않는다.
func start_new_game() -> void:
	reset()
	for id in INITIAL_AFFECTION:
		affection[id] = INITIAL_AFFECTION[id]
	start_week()


## 새 게임 상태로 되돌린다. 시그널은 내지 않는다. 시작 호감도는 넣지 않는다 (start_new_game 참고).
func reset() -> void:
	affection.clear()
	flags.clear()
	day = 0
	time_slot = 0
	week_start_affection.clear()
	appointment = ""
	appointment_done = false


# --- 호감도 ---

func get_affection(id: String) -> int:
	return int(affection.get(id, AFFECTION_MIN))


## 호감도를 delta만큼 더하고(음수면 뺀다) 0~100으로 제한한다.
func add_affection(id: String, delta: int) -> void:
	if not CHARACTER_IDS.has(id):
		push_warning("GameState: 공략 대상 목록에 없는 캐릭터 id입니다: %s" % id)
	var old_value: int = get_affection(id)
	var new_value: int = clampi(old_value + delta, AFFECTION_MIN, AFFECTION_MAX)
	affection[id] = new_value
	if new_value != old_value:
		affection_changed.emit(id, new_value)


# --- 플래그 ---

func set_flag(key: String, value: Variant) -> void:
	# 타입이 다른 값끼리 != 로 비교하면 런타임 에러가 날 수 있어 타입부터 비교한다.
	var changed: bool = not flags.has(key) \
		or typeof(flags[key]) != typeof(value) \
		or flags[key] != value
	flags[key] = value
	if changed:
		flag_changed.emit(key, value)


func get_flag(key: String, default: Variant = null) -> Variant:
	return flags.get(key, default)


func has_flag(key: String) -> bool:
	return flags.has(key)


# --- 날짜·시간대 (#53) ---

## 요일 번호. 0 = 월 … 6 = 일.
func get_weekday() -> int:
	return day % 7


## 요일 id ("mon" 등). 일정 데이터(data/weekday_schedule.json)의 키와 같다.
func get_weekday_id() -> String:
	return WEEKDAY_IDS[get_weekday()]


## 요일 표시 이름 ("월" 등).
func get_weekday_name() -> String:
	return WEEKDAY_NAMES[get_weekday()]


## 토·일요일인가. (#54)
func is_weekend() -> bool:
	return is_weekend_day(day)


static func is_weekend_day(some_day: int) -> bool:
	return posmod(some_day, 7) >= FIRST_WEEKEND_DAY


## 그 날짜의 시간대 id 목록. 평일은 TIME_SLOT_IDS, 주말은 WEEKEND_SLOT_IDS. (#54)
static func get_slot_ids_for_day(some_day: int) -> Array[String]:
	return WEEKEND_SLOT_IDS if is_weekend_day(some_day) else TIME_SLOT_IDS


## 시간대 id ("arrive", 주말이면 "morning" 등). 일정 데이터의 키와 같다.
func get_time_slot_id() -> String:
	return get_slot_ids_for_day(day)[time_slot]


## 시간대 표시 이름 ("등교", 주말이면 "오전" 등).
func get_time_slot_name() -> String:
	var names: Array[String] = WEEKEND_SLOT_NAMES if is_weekend() else TIME_SLOT_NAMES
	return names[time_slot]


## 날짜와 시간대를 직접 정한다. 범위를 벗어난 값은 가장 가까운 값으로 맞춘다.
## 시간대 범위는 그 날짜가 평일인지 주말인지에 따라 다르다.
## 월요일 등교로 들어오면 이번 주 시작 호감도를 기록한다(start_week). (#54)
func set_time(new_day: int, new_time_slot: int) -> void:
	new_day = maxi(new_day, 0)
	new_time_slot = clampi(new_time_slot, 0, get_slot_ids_for_day(new_day).size() - 1)
	if new_day == day and new_time_slot == time_slot:
		return
	day = new_day
	time_slot = new_time_slot
	if get_weekday() == 0 and time_slot == 0:
		start_week()
	time_changed.emit(day, time_slot)


## 다음 시간대로 넘긴다. 마지막 시간대(평일 하교, 주말 밤) 다음은 다음 날 첫 시간대다.
func advance_time_slot() -> void:
	if time_slot + 1 < get_slot_ids_for_day(day).size():
		set_time(day, time_slot + 1)
	else:
		set_time(day + 1, 0)


## 오늘의 마지막 시간대(평일 하교, 주말 밤)인가.
func is_last_time_slot() -> bool:
	return time_slot == get_slot_ids_for_day(day).size() - 1


# --- 이번 주 호감도 변화 (#54) ---

## 지금 호감도를 이번 주 시작 값으로 기록한다. 월요일 등교로 set_time 하면 자동으로 부른다.
func start_week() -> void:
	week_start_affection = affection.duplicate()


## 이번 주가 시작될 때의 호감도.
func get_week_start_affection(id: String) -> int:
	return int(week_start_affection.get(id, AFFECTION_MIN))


## 이번 주 호감도 변화량 (지금 - 이번 주 시작).
func get_week_affection_change(id: String) -> int:
	return get_affection(id) - get_week_start_affection(id)


# --- 주말 약속 (#54) ---

## 지금 호감도로 id 에게 주말 약속을 걸면 어떻게 되는지. 약속 규칙은 여기 한 곳에만 둔다.
##   APPOINTMENT_MIN_AFFECTION(60) 이상: APPOINTMENT_ACCEPTED (성사)
##   FRIEND_MIN_AFFECTION(30) ~ 59: APPOINTMENT_REFUSED (친구 단계 거절)
##   0 ~ 29: APPOINTMENT_NO_REPLY (읽고 답 없음)
## DM 대본은 이 결과로 분기한다. 예:
##   if GameState.get_appointment_result("eunbyeol") == GameState.APPOINTMENT_ACCEPTED
func get_appointment_result(id: String) -> String:
	var value: int = get_affection(id)
	if value >= APPOINTMENT_MIN_AFFECTION:
		return APPOINTMENT_ACCEPTED
	if value >= FRIEND_MIN_AFFECTION:
		return APPOINTMENT_REFUSED
	return APPOINTMENT_NO_REPLY


## id 와 주말 약속을 잡는다. 한 주에 한 명이라 이전 약속은 덮어쓴다.
func set_appointment(id: String) -> void:
	if not CHARACTER_IDS.has(id):
		push_warning("GameState: 공략 대상 목록에 없는 캐릭터 id입니다: %s" % id)
	if appointment == id and not appointment_done:
		return
	appointment = id
	appointment_done = false
	appointment_changed.emit(appointment, appointment_done)


## 약속을 없앤다 (다음 주로 넘어갈 때 등).
func clear_appointment() -> void:
	if appointment == "" and not appointment_done:
		return
	appointment = ""
	appointment_done = false
	appointment_changed.emit(appointment, appointment_done)


## 약속이 있는가. id 를 주면 그 캐릭터와의 약속인지까지 본다. 데이트를 마친 약속도 포함한다.
func has_appointment(id: String = "") -> bool:
	return appointment != "" and (id == "" or appointment == id)


## 약속한 데이트를 했다고 표시한다. 약속이 없으면 무시한다.
func mark_appointment_done() -> void:
	if appointment == "" or appointment_done:
		return
	appointment_done = true
	appointment_changed.emit(appointment, appointment_done)


## 아직 하지 않은 데이트 약속이 있는가 (주말 칸 메뉴에 데이트를 띄울지).
func has_pending_date() -> bool:
	return appointment != "" and not appointment_done


# --- 세이브용 직렬화 ---

## 현재 상태를 복사한 Dictionary로 돌려준다. 반환값을 고쳐도 GameState는 바뀌지 않는다.
func to_dict() -> Dictionary:
	return {
		"affection": affection.duplicate(true),
		"flags": flags.duplicate(true),
		"day": day,
		"time_slot": time_slot,
		"week_start_affection": week_start_affection.duplicate(true),
		"appointment": appointment,
		"appointment_done": appointment_done,
	}


## to_dict()로 만든 데이터로 상태를 덮어쓴다. 빠진 항목은 비운다.
## 호감도는 다시 0~100으로 제한한다. 시그널은 내지 않는다.
func from_dict(data: Dictionary) -> void:
	reset()
	var saved_affection: Dictionary = data.get("affection", {})
	for id in saved_affection:
		affection[String(id)] = clampi(int(saved_affection[id]), AFFECTION_MIN, AFFECTION_MAX)
	var saved_flags: Dictionary = data.get("flags", {})
	flags = saved_flags.duplicate(true)
	# 날짜·시간대가 없는 예전 데이터는 첫 주 월요일 등교로 본다.
	day = maxi(int(data.get("day", 0)), 0)
	time_slot = clampi(int(data.get("time_slot", 0)), 0, get_slot_ids_for_day(day).size() - 1)
	# 이번 주 시작 호감도·주말 약속이 없는 예전 데이터는 0에서 시작, 약속 없음으로 본다. (#54)
	var saved_week_start: Dictionary = data.get("week_start_affection", {})
	for id in saved_week_start:
		week_start_affection[String(id)] = clampi(int(saved_week_start[id]), AFFECTION_MIN, AFFECTION_MAX)
	appointment = String(data.get("appointment", ""))
	appointment_done = appointment != "" and bool(data.get("appointment_done", false))
