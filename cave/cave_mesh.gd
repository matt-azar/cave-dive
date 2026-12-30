class_name CaveMesh
extends Resource
## The baked cave, cut into chunks so that hidden parts are not drawn.

@export var chunks: Array[ArrayMesh] = []
## Loose rock lying on the floors: position, with the size in w.
@export var rocks := PackedVector4Array()
## Thin orange plates on the walls at the Cornflakes, as pairs of position and wall direction.
@export var plates := PackedVector3Array()
