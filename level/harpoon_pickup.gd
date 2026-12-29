class_name HarpoonPickup
extends Node3D
## A harpoon that lies or leans somewhere on the level, or two or three side by side. The player takes
## them all at once with E, and then they are gone for good, also after a failure and in a loaded
## game. What she does with them is up to her: "gives" and "amount" of the Interactable tell her what
## she got.
##
## The harpoon lies along z with its point at -z, and the origin is in the middle of it. The others
## lie beside it along x.

## The keys in texts/ of what the player reads, by the number of harpoons.
const PROMPTS: Dictionary[int, String] = {
	1: "PROMPT_TAKE_HARPOON", 2: "PROMPT_TAKE_HARPOONS_2", 3: "PROMPT_TAKE_HARPOONS_3",
}

@export_range(1, 3) var amount: int = 1

@onready var _interactable: Interactable = $Interactable
@onready var _harpoons: Array[Node] = $Harpoons.get_children()


func _ready() -> void:
	_interactable.amount = amount
	_interactable.prompt = PROMPTS[amount]
	for index: int in _harpoons.size():
		_harpoons[index].visible = index < amount
	_interactable.used.connect(_on_used)
	QuestState.saving.connect(_on_saving)
	QuestState.loaded.connect(_on_loaded)


func is_taken() -> bool:
	return not _interactable.enabled


func _on_used(_user: Node3D) -> void:
	_vanish()


## The nodes stay, unseen and without use: whoever hears of the use may still look at them.
func _vanish() -> void:
	_interactable.enabled = false
	hide()


func _on_saving(save: SaveGame) -> void:
	if is_taken():
		save.things_taken.append(SaveGame.name_of(self))


func _on_loaded(save: SaveGame) -> void:
	if SaveGame.name_of(self) in save.things_taken:
		_vanish()
