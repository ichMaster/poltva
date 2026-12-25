class_name Matches
extends Node3D
## A sealed tube with dry matches, the money of the station. The player takes it with E, and
## then it is gone for good, also after a failure. PlayerPurse counts the matches in it.
##
## The tube lies along x. The origin is on the ground below its middle. It has no light of its
## own: its metal glints when a lamp shines on it.

const BALANCE: Balance = preload("res://data/balance.tres")

@onready var _interactable: Interactable = $Interactable


func _ready() -> void:
	_interactable.amount = BALANCE.matches_in_tube
	_interactable.used.connect(_on_used)


func is_taken() -> bool:
	return not _interactable.enabled


## The nodes stay, unseen and without use: whoever hears of the use may still look at them.
func _on_used(_user: Node3D) -> void:
	_interactable.enabled = false
	hide()
