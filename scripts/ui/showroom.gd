class_name Showroom
extends RefCounted
## The garage set for the 3D car previews (car select and the menu turntable): backdrop and turntable.
## No lights of its own: each preview keeps its camera, sun and ambient.

const DIR := "res://assets/driftline_pack2/models/showroom/"
const DECK_Y := 0.2   # top of the turntable


## Adds the set to a preview viewport. Returns the spinning root: it sits at deck height, so a car added to it
## stands on the turntable, and rotating it turns both.
static func add(vp: Node) -> Node3D:
	vp.add_child((load(DIR + "Showroom_Backdrop.glb") as PackedScene).instantiate())
	var root := Node3D.new()
	root.position.y = DECK_Y
	vp.add_child(root)
	var table := (load(DIR + "Showroom_Turntable.glb") as PackedScene).instantiate() as Node3D
	table.position.y = -DECK_Y
	root.add_child(table)
	return root
