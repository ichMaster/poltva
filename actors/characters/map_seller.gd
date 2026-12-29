class_name MapSeller
extends Character
## Somebody who sells maps or hands them out. The maps lie on a thing of its own, MapOffer, which takes the
## matches. The seller only says something about it, and nobody gets a map where the seller is not.

@export_group("Trade")
## The key in texts/ of the text beside the maps while she has a weapon in her hands.
@export var offer_with_weapon: String = "PROMPT_BUY_MAP_ARMED"
## What is said by turns when she has got a map, and when she has too few matches. Whoever takes no matches needs
## no line for the second.
@export var sold_lines: Array[StringName] = []
@export var poor_lines: Array[StringName] = []
## The talk that goes on by itself after a purchase, if it is true then. Empty: none.
@export var talk_after_sale: StringName = &""

## What there is still to say about the trade, once nobody speaks. Only the last thing counts.
var _to_say: StringName = &""
## What is being said about the trade now.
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
	_offer.prompt = offer_with_weapon if _offer.only_tells else _offer_prompt
	if _to_say == &"":
		return
	if her == null or her.holds_weapon or _talk.is_too_far(her):
		_to_say = &""
	elif can_talk():
		_talk.say(_to_say, her.get_parent() as Node3D, false, talk_after_sale if _to_say in sold_lines else &"")
		_says = _to_say
		_to_say = &""


func _on_sold(_user: Node3D) -> void:
	_to_say = sold_lines[_sold_count % sold_lines.size()]
	_sold_count += 1


## Pressing E again and again gets one refusal and not one after another.
func _on_refused(_user: Node3D) -> void:
	if _says in poor_lines or _to_say in poor_lines:
		return
	_to_say = poor_lines[_poor_count % poor_lines.size()]
	_poor_count += 1
