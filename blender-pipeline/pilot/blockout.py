"""Blockout a poker chip at real scale (39mm dia, 3.3mm thick) with 8 edge-notch cutters."""
import bpy, math, sys
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=0.0195, depth=0.0033, location=(0,0,0.00165))
chip = bpy.context.active_object; chip.name = "SM_PokerChip"
cutters = []
for i in range(8):
    a = i * math.tau / 8
    bpy.ops.mesh.primitive_cube_add(size=1, location=(math.cos(a)*0.0195, math.sin(a)*0.0195, 0.00165))
    c = bpy.context.active_object; c.name = f"Cut{i}"
    c.scale = (0.004, 0.003, 0.0012); c.rotation_euler[2] = a
    bpy.ops.object.transform_apply(scale=True, rotation=True)
    c.display_type = 'WIRE'; c.hide_render = True
    cutters.append(c.name)
out = sys.argv[sys.argv.index("--")+1]
bpy.ops.wm.save_as_mainfile(filepath=out)
print("@@JSON@@" + '{"ok": true, "chip": "SM_PokerChip", "cutters": %d}' % len(cutters))
