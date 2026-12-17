"""Pipeline smoke test: one model -> palette -> GLB + manifest + preview render."""

import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lib"))
import me_kit as K  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")

K.reset_scene()
b = K.Builder("SmokeBox")
b.box((0, 0, 1), (2, 2, 2), "cardboard")
b.box((0, 0, 2.01), (0.6, 2.02, 0.04), "tape")
b.box((0, 1.0, 1.2), (0.8, 0.05, 0.5), "red")  # front label: asymmetric feature on the front (+Y)
obj = b.finish()
K.export_glb([obj], os.path.join(OUT, "Smoke.glb"))
K.write_manifest([obj], os.path.join(OUT, "Smoke.json"))
K.render_preview([obj], os.path.join(OUT, "Smoke.png"))
print("SMOKE OK", K.stats(obj))
