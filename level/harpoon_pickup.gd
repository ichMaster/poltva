class_name HarpoonPickup
extends Node3D
## A harpoon that lies or leans somewhere on the level. The player takes it with E, and then it
## is gone for good, also after a failure and in a loaded game. What she does with it is up to
## her: "gives" of the Interactable tells her what she got.
##
## The harpoon lies along z with its point at -z, and the origin is in the middle of it.

@onready var _interactable: Interactable = $Interactable


func _ready() -> void:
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
