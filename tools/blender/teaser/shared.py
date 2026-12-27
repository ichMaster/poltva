"""Models that several sets use, each in a file of its own."""

import kit
import things


def build():
    b = kit.Batch(5)
    things.lantern(b)
    b.build()
    kit.export("lantern.glb")

    kit.reset()
    b = kit.Batch(6)
    things.wall_lamp(b)
    b.build()
    kit.export("wall_lamp.glb")

    kit.reset()
    b = kit.Batch(7)
    things.boat(b, "Boat")
    b.build()
    kit.export("boat.glb")

    kit.reset()
    b = kit.Batch(8)
    things.crate(b, "Crate", (0, 0, 0), (0.5, 0.6, 0.42), 84)
    b.build()
    kit.export("crate.glb")
