class_name Yurchyk
extends Character
## The boy who draws and sells maps. The board with the maps beside him is a thing of its own,
## MapOffer, which takes the matches. He only says something about it.

const SOLD: Array[StringName] = [&"yurchyk_sold_01", &"yurchyk_sold_02"]
const POOR: Array[StringName] = [&"yurchyk_poor_01", &"yurchyk_poor_02"]
const OFFER_WITH_WEAPON: String = "Сховайте зброю, щоб купити мапу"

## What he still has to say about the trade, once nobody speaks. Only the last thing counts.
var _to_say: StringName = &""
## What he is saying about the trade now.
var _says: StringName = &""
var _sold_count: int = 0
var _poor_count: int = 0
var _offer_prompt: String = ""

@onready var _offer: MapOffer = $MapOffer


func _ready() -> void:
	super()
	_talk.ended.connect(func() -> void: _says = &"")
	_offer_prompt = _offer.prompt
	_offer.sold.connect(_on_sold)
	_offer.refused.connect(_on_refused)


func _live(delta: float) -> void:
	super(delta)
	var her: Target = Target.find_player(get_tree())
	_offer.only_tells = her != null and her.holds_weapon
	_offer.prompt = OFFER_WITH_WEAPON if _offer.only_tells else _offer_prompt
	if _to_say == &"":
		return
	if her == null or her.holds_weapon or _talk.is_too_far(her):
		_to_say = &""
	elif can_talk():
		_talk.say(_to_say, her.get_parent() as Node3D)
		_says = _to_say
		_to_say = &""


func _on_sold(_user: Node3D) -> void:
	_to_say = SOLD[_sold_count % SOLD.size()]
	_sold_count += 1


## Pressing E again and again gets one refusal and not one after another.
func _on_refused(_user: Node3D) -> void:
	if _says in POOR or _to_say in POOR:
		return
	_to_say = POOR[_poor_count % POOR.size()]
	_poor_count += 1
