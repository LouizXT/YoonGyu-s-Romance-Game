extends Node
## 게임 진행 상태(호감도·사건 플래그·날짜와 시간대)를 한 곳에서 관리하는 autoload. (#52, #53)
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

const AFFECTION_MIN: int = 0
const AFFECTION_MAX: int = 100

## 공략 대상 캐릭터 id. 대본에서도 이 문자열을 그대로 쓴다.
const EUNBYEOL: String = "eunbyeol" # 은별
const EUNWOO: String = "eunwoo" # 은우
const YUNSEO: String = "yunseo" # 윤서
## 공략 대상 목록. 민아는 포함 여부가 미정이라 넣지 않았다.
## 캐릭터를 추가할 때는 상수 하나를 만들고 이 배열에 넣기만 하면 된다.
const CHARACTER_IDS: Array[String] = [EUNBYEOL, EUNWOO, YUNSEO]

## 요일 id와 화면 표시 이름. day % 7 이 이 배열의 번호다. 0 = 월요일. (#53)
const WEEKDAY_IDS: Array[String] = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]
const WEEKDAY_NAMES: Array[String] = ["월", "화", "수", "목", "금", "토", "일"]
## 평일 시간대 id와 화면 표시 이름. time_slot 이 이 배열의 번호다. (#53)
## 주말 칸(토 오전 등)은 주말 단계(#54)에서 따로 정한다.
const TIME_SLOT_IDS: Array[String] = ["arrive", "class", "lunch", "after_school", "leave"]
const TIME_SLOT_NAMES: Array[String] = ["등교", "수업", "점심", "방과후", "하교"]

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
## 오늘의 시간대 번호 (TIME_SLOT_IDS 의 번호). 0 = 등교. (#53)
var time_slot: int = 0


## 새 게임 상태로 되돌린다. 시그널은 내지 않는다.
func reset() -> void:
	affection.clear()
	flags.clear()
	day = 0
	time_slot = 0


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


## 시간대 id ("arrive" 등). 일정 데이터의 키와 같다.
func get_time_slot_id() -> String:
	return TIME_SLOT_IDS[time_slot]


## 시간대 표시 이름 ("등교" 등).
func get_time_slot_name() -> String:
	return TIME_SLOT_NAMES[time_slot]


## 날짜와 시간대를 직접 정한다. 범위를 벗어난 값은 가장 가까운 값으로 맞춘다.
func set_time(new_day: int, new_time_slot: int) -> void:
	new_day = maxi(new_day, 0)
	new_time_slot = clampi(new_time_slot, 0, TIME_SLOT_IDS.size() - 1)
	if new_day == day and new_time_slot == time_slot:
		return
	day = new_day
	time_slot = new_time_slot
	time_changed.emit(day, time_slot)


## 다음 시간대로 넘긴다. 하교 다음은 다음 날 등교다.
func advance_time_slot() -> void:
	if time_slot + 1 < TIME_SLOT_IDS.size():
		set_time(day, time_slot + 1)
	else:
		set_time(day + 1, 0)


## 오늘의 마지막 시간대(하교)인가.
func is_last_time_slot() -> bool:
	return time_slot == TIME_SLOT_IDS.size() - 1


# --- 세이브용 직렬화 ---

## 현재 상태를 복사한 Dictionary로 돌려준다. 반환값을 고쳐도 GameState는 바뀌지 않는다.
func to_dict() -> Dictionary:
	return {
		"affection": affection.duplicate(true),
		"flags": flags.duplicate(true),
		"day": day,
		"time_slot": time_slot,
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
	time_slot = clampi(int(data.get("time_slot", 0)), 0, TIME_SLOT_IDS.size() - 1)
