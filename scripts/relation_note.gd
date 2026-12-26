extends RefCounted
## 학생증의 관계 노트 한 명분을 만드는 도구 (#116).
## 화면(student_card.gd)과 분리해 값만 다룬다. GameState 는 읽기만 하고 바꾸지 않는다.
##
## 기준 호감도·단서 플래그·결정적 순간 플래그는 엔딩 판정과 같은 data/ending_rules.json 의 값
## (min_affection, clues, choice_flag)을 읽는다. 노트의 문구에는 숫자를 적지 않고 {min_affection},
## {appointment_min} 자리에 채운다.

const STATE_DONE: String = "done"
const STATE_OPEN: String = "open"
const STATE_MISSED: String = "missed"

## 호감도 80 이상은 "특별한 사이" (설계 문서). 30 과 60 은 GameState 의 상수를 쓴다.
const SPECIAL_MIN_AFFECTION: int = 80

const KIND_DATE: String = "date"
const KIND_AFFECTION: String = "affection"
const KIND_CLUE: String = "clue"
const KIND_MOMENT: String = "moment"


## 호감도에 맞는 관계 단계 이름.
static func stage_name(affection: int) -> String:
	if affection >= SPECIAL_MIN_AFFECTION:
		return "특별한 사이"
	if affection >= GameState.APPOINTMENT_MIN_AFFECTION:
		return "썸"
	if affection >= GameState.FRIEND_MIN_AFFECTION:
		return "친구"
	return "아는 사이"


## id 캐릭터의 노트. rule 은 ending_rules.json 의 그 캐릭터 항목.
## {"id", "name", "affection", "min_affection", "stage", "conditions": [{"kind", "text", "state"}]}
## 얻지 않은 단서·결정적 순간은 "hidden" 문구만 담고 "shown" 문구는 결과에 넣지 않는다.
static func build(id: String, rule: Dictionary) -> Dictionary:
	var affection: int = GameState.get_affection(id)
	var min_affection: int = int(rule.get("min_affection", 0))
	var conditions: Array[Dictionary] = []
	for entry in rule.get("note", []):
		var condition := _condition(id, rule, entry, affection, min_affection)
		if not condition.is_empty():
			conditions.append(condition)
	return {
		"id": id,
		"name": String(rule.get("name", id)),
		"affection": affection,
		"min_affection": min_affection,
		"stage": stage_name(affection),
		"conditions": conditions,
	}


static func _condition(id: String, rule: Dictionary, entry: Dictionary, affection: int, min_affection: int) -> Dictionary:
	var kind: String = String(entry.get("kind", ""))
	var state: String = STATE_OPEN
	var text: String = String(entry.get("text", ""))
	match kind:
		KIND_DATE:
			var result: Variant = GameState.get_flag("date_result_%s" % id, "")
			if result == "success":
				state = STATE_DONE
			elif result == "fail":
				state = STATE_MISSED
		KIND_AFFECTION:
			if affection >= min_affection:
				state = STATE_DONE
		KIND_CLUE:
			var clues: Array = rule.get("clues", [])
			var index: int = int(entry.get("index", 0))
			var known: bool = index >= 0 and index < clues.size() and GameState.has_flag(String(clues[index]))
			state = STATE_DONE if known else STATE_OPEN
			text = String(entry.get("shown" if known else "hidden", ""))
		KIND_MOMENT:
			var opened: bool = GameState.get_flag(String(rule.get("choice_flag", "")), false) == true
			state = STATE_DONE if opened else STATE_OPEN
			text = String(entry.get("shown" if opened else "hidden", ""))
		_:
			return {}
	text = text.replace("{min_affection}", str(min_affection))
	text = text.replace("{appointment_min}", str(GameState.APPOINTMENT_MIN_AFFECTION))
	return {"kind": kind, "text": text, "state": state}
