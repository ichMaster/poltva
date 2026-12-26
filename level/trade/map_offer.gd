class_name MapOffer
extends Interactable
## The board with the maps of Yurchyk. It stands beside him, and he says his lines himself:
## "sold" and "refused" tell him what has happened.
##
## The origin is on the floor below the middle, and the buyer stands on the side -z, where a
## figure with the same rotation looks. The board is solid, so the navigation is baked again when
## it has been put somewhere else.

## Somebody has bought a map. The player keeps it, see PlayerPurse.
signal sold(user: Node3D)

const BALANCE: Balance = preload("res://data/balance.tres")


func _ready() -> void:
	super()
	price = BALANCE.map_price_matches
	used.connect(sold.emit)
