class_name MusicPieces
extends Resource
## What tools/music/ has measured in the pieces of audio/music. It writes pieces.tres together
## with them; nobody edits that file by hand.

## How long each piece is.
@export var seconds: Dictionary[StringName, float] = {}
## Pieces without an end. From its last moment such a piece goes on at this second.
@export var goes_on_from: Dictionary[StringName, float] = {}
## The moments between two phrases, at which a piece can give way to another one.
@export var rests: Dictionary[StringName, PackedFloat32Array] = {}
