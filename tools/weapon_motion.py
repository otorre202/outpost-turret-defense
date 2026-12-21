"""Run with Blender --background --factory-startup --python tools/weapon_motion.py.
To bake edited curves, open the saved blend in background mode and append -- --bake.
One Blender unit = one stud. +Y points down the barrel, +Z up.
"""
import sys
from pathlib import Path
from math import radians
import bpy
from mathutils import Matrix

ROOT = Path(__file__).resolve().parents[1]

# Frame, lateral, forward, lift, pitch, cant, yaw, elbow opening in torso space.
CLIPS = {
    "Raise": [
        (0, .045, -.08, -.46, -35, -9, -4, .14),
        (3, .055, -.06, -.48, -37, -10, -4, .16),
        (8, .04, .045, -.30, -28, -7, -2, .22),
        (14, .012, .055, -.065, -10, -3, 1, .15),
        (19, 0, -.018, .012, 1.4, .9, .3, .045),
        (23, 0, .004, -.004, -.45, -.25, 0, .01),
        (27, 0, 0, 0, 0, 0, 0, 0)],
    "Kick": [
        (0, 0, 0, 0, 0, 0, 0, 0),
        (1, .006, -.155, .018, 4.4, -.9, -.3, .07),
        (2, .008, -.092, .024, 4.8, -.55, -.2, .095),
        (4, -.002, .009, -.006, -.5, .2, .08, .02),
        (6, 0, 0, 0, 0, 0, 0, 0)],
    "Breathe": [
        (0, 0, 0, 0, 0, 0, 0, 0),
        (25, .004, -.005, .012, .19, .22, -.09, .016),
        (49, 0, 0, 0, 0, 0, 0, 0),
        (84, -.003, .004, -.009, -.13, -.14, .07, -.012),
        (108, 0, 0, 0, 0, 0, 0, 0)]
}

def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = 30
    scene.frame_end = 108
    scene.frame_start = 0
    for i, (name, keys) in enumerate(CLIPS.items()):
        bpy.ops.object.empty_add(type='ARROWS', location=(i * 2, 0, 0))
        base = bpy.context.object
        base.name = name + " Station"
        bpy.ops.object.empty_add(type='PLAIN_AXES')
        ctrl = bpy.context.object
        ctrl.name, ctrl.parent = name, base
        ctrl.rotation_mode = 'XYZ'
        # Grip landmarks relative to GunGrip.C1. Visible axes allow adjustment without the game mesh.
        for label, pos in [('Trigger', (.064, .053, -.339)), ('Support', (-.036, 1.088, -.429)),
                           ('Stock', (0, -.47, 0)), ('Bore', (0, 1.9, 0))]:
            bpy.ops.object.empty_add(type='SPHERE', radius=.075)
            obj = bpy.context.object
            obj.name, obj.parent, obj.location = name + " " + label, ctrl, pos
        bpy.ops.mesh.primitive_cube_add()
        body = bpy.context.object
        body.name, body.parent = name + " bore guide", ctrl
        body.location, body.scale = (0, .715, 0), (.075, 1.185, .075)
        for f, x, y, z, pitch, roll, yaw, elbow in keys:
            ctrl.location = (x, y, z)
            ctrl.rotation_euler = tuple(map(radians, (pitch, roll, yaw)))
            ctrl["elbow"] = float(elbow)
            for prop in ("location", "rotation_euler", '["elbow"]'):
                ctrl.keyframe_insert(data_path=prop, frame=f)
        ctrl.animation_data.action.name = name + " Motion"
    scene.frame_set(0)
    path = ROOT / "tools/WeaponMotion.blend"
    if path.exists():
        raise FileExistsError("Keep the existing blend. Use -- --bake to export it.")
    bpy.ops.wm.save_as_mainfile(filepath=str(path), compress=True)

if "--bake" not in sys.argv:
    if not bpy.app.background or bpy.data.filepath:
        raise RuntimeError("Start with --background --factory-startup")
    build()

scene = bpy.context.scene
basis = Matrix(((1,0,0),(0,0,1),(0,-1,0)))
lines = ["--!strict", "-- Baked from tools/WeaponMotion.blend by weapon_motion.py at 30 fps.",
         "-- Local weapon offsets and elbow opening. Interpolate between samples.", "return {"]
for name, keys in CLIPS.items():
    lines.append("\t" + name + " = {")
    ctrl = bpy.data.objects[name]
    frames = list(range(0, keys[-1][0]+1, 3 if name == "Breathe" else 1))
    for f in frames:
        scene.frame_set(f)
        pos = basis @ ctrl.location
        q = (basis @ ctrl.rotation_euler.to_matrix() @ basis.transposed()).to_quaternion()
        vals = ", ".join(f"{v:.7g}" for v in (*pos, q.x, q.y, q.z, q.w))
        lines.append(f"\t\t{{offset = CFrame.new({vals}), elbow = {ctrl['elbow']:.7g}}},")
    lines.append("\t},")
lines.append("}")
(ROOT / "src/common/Config/WeaponMotion.luau").write_text("\n".join(lines)+"\n", encoding="utf8")
print("Baked", list(CLIPS))
