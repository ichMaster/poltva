class_name MapOffer
extends Interactable
## The board with the maps of Yurchyk, or the crate with those of Sych. It stands beside the seller, who says
## his lines himself: "sold" and "refused" tell him what has happened.
##
## The board gives the map that Yurchyk is told to draw, PlayerPurse.FREE_MAP, for nothing. The crate gives the
## one with the abandoned tunnels on it, PlayerPurse.TRUE_MAP, for matches.
##
## The origin is on the floor below the middle, and the buyer stands on the side -z, where a
## figure with the same rotation looks. The board is solid, so the navigation is baked again when
## it has been put somewhere else.

## Somebody has got a map. The player keeps it, see PlayerPurse.
signal sold(user: Node3D)

const BALANCE: Balance = preload("res://data/balance.tres")


func _ready() -> void:
	super()
	price = 0 if gives == PlayerPurse.FREE_MAP else BALANCE.map_price_matches
	used.connect(sold.emit)
