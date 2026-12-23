class_name Layers
extends RefCounted
## The collision layers, so nobody has to remember numbers.

## Things you bump into: trees, walls, crates, the player.
const SOLID := 1
## The edge of the water. Stops walkers and rolling things, but not what flies.
const WATER_EDGE := 2
