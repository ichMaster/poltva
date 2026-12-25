class_name Matches
extends Node3D
## A sealed tube with dry matches, the money of the station. The player takes it with E, and
## then it is gone for good, also after a failure and in a loaded game. PlayerPurse counts the
## matches in it.
##
## The tube lies along x. The origin is on the ground below its middle. It has no light of its
## own: its metal glints when a lamp shines on it.

const BALANCE: Balance = preload("res://data/balance.tres")

@onready var _interactable: Interactable = $Interactable


func _ready() -> void:
	_interactable.amount = BALANCE.matches_in_tube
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
