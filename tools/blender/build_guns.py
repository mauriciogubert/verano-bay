# Builds the blocky gun models in Blender (hosted 3D Jutsu project "Verano Bay blocky guns"), one box per part, and
# renders a side view. Export: read each GUN_<id> empty's children back into Roblox handle space and regenerate
# src/shared/Config/GunModels.luau (Blender (x, y, z) -> Roblox (x, z, -y); scale (sx, sy, sz) -> size (sx, sz, sy)).
# Runs inside Blender with an artifacts registry (3D Jutsu); drop the render block to run it in a local Blender.
import bpy, math

# Gun specs in ROBLOX handle space (studs): X right, Y up, Z back. The muzzle is at -length/2, the butt at
# +length/2, the hand at (0, -0.3*height, 0.2*length). Each box: name, size, pos, colour (sRGB 0-255), pitch about X
# in degrees, material ("plastic" or "neon").
NAVY = (46, 56, 92); SLATE = (78, 90, 120); WOOD = (150, 72, 40); DARK = (30, 32, 40); BRASS = (200, 160, 60)
BLUEGREY = (88, 100, 130); SMGNAVY = (35, 42, 66); PERI = (170, 175, 210); PERIDK = (60, 62, 82)
GREY = (70, 72, 80); BLACK = (28, 28, 32); YELLOW = (230, 190, 40); SNAVY = (40, 50, 80); SSLATE = (70, 85, 120)
CYAN = (60, 220, 255); STEEL = (120, 124, 132)

GUNS = {
 "K7": (3.2, 1.0, [
  ("Receiver", (0.30, 0.38, 1.10), (0, 0.05, 0.15), NAVY, 0, "plastic"),
  ("RearBlock", (0.26, 0.12, 0.30), (0, 0.30, 0.50), SLATE, 0, "plastic"),
  ("Barrel", (0.12, 0.12, 1.00), (0, 0.10, -1.10), NAVY, 0, "plastic"),
  ("Handguard", (0.28, 0.26, 0.60), (0, 0.02, -0.70), WOOD, 0, "plastic"),
  ("GasTube", (0.10, 0.08, 0.55), (0, 0.20, -0.70), NAVY, 0, "plastic"),
  ("FrontPost", (0.06, 0.18, 0.06), (0, 0.24, -1.45), NAVY, 0, "plastic"),
  ("BrassDot", (0.07, 0.06, 0.06), (0, 0.10, -1.50), BRASS, 0, "plastic"),
  ("Grip", (0.20, 0.42, 0.20), (0, -0.30, 0.62), WOOD, -15, "plastic"),
  ("MagTop", (0.18, 0.35, 0.24), (0, -0.30, 0.05), DARK, 10, "plastic"),
  ("MagBottom", (0.18, 0.30, 0.22), (0, -0.56, -0.04), DARK, 25, "plastic"),
  ("TriggerGuard", (0.06, 0.04, 0.24), (0, -0.21, 0.38), DARK, 0, "plastic"),
  ("StockTop", (0.24, 0.16, 0.82), (0, 0.06, 1.10), WOOD, 0, "plastic"),
  ("StockWedge", (0.24, 0.28, 0.82), (0, -0.14, 1.12), WOOD, -8, "plastic"),
  ("ButtPlate", (0.26, 0.46, 0.06), (0, -0.06, 1.57), NAVY, 0, "plastic"),
 ]),
 "MX": (2.2, 1.0, [
  ("Body", (0.28, 0.34, 1.10), (0, 0.05, 0.0), SMGNAVY, 0, "plastic"),
  ("Shroud", (0.18, 0.18, 0.45), (0, 0.10, -0.75), SLATE, 0, "plastic"),
  ("Muzzle", (0.10, 0.10, 0.15), (0, 0.10, -1.025), BLACK, 0, "plastic"),
  ("Rail", (0.12, 0.06, 0.90), (0, 0.25, 0.0), SLATE, 0, "plastic"),
  ("Grip", (0.18, 0.40, 0.20), (0, -0.30, 0.42), BLACK, -12, "plastic"),
  ("Mag", (0.16, 0.50, 0.20), (0, -0.38, -0.08), DARK, 5, "plastic"),
  ("TriggerGuard", (0.06, 0.04, 0.20), (0, -0.16, 0.22), BLACK, 0, "plastic"),
  ("Stock", (0.22, 0.24, 0.50), (0, 0.0, 0.85), SLATE, 0, "plastic"),
  ("ButtPad", (0.24, 0.34, 0.06), (0, -0.04, 1.07), BLACK, 0, "plastic"),
 ]),
 "R12": (3.4, 0.8, [
  ("Receiver", (0.28, 0.34, 0.70), (0, 0.04, 0.20), BLUEGREY, 0, "plastic"),
  ("Barrel", (0.14, 0.14, 1.55), (0, 0.12, -0.92), BLUEGREY, 0, "plastic"),
  ("MagTube", (0.12, 0.12, 1.20), (0, -0.04, -0.75), SLATE, 0, "plastic"),
  ("Forend", (0.24, 0.20, 0.55), (0, -0.04, -0.80), WOOD, 0, "plastic"),
  ("Bead", (0.05, 0.05, 0.05), (0, 0.215, -1.64), BRASS, 0, "plastic"),
  ("TriggerGuard", (0.06, 0.04, 0.20), (0, -0.17, 0.42), DARK, 0, "plastic"),
  ("Grip", (0.22, 0.26, 0.36), (0, -0.10, 0.72), WOOD, -12, "plastic"),
  ("Stock", (0.24, 0.34, 0.80), (0, -0.12, 1.25), WOOD, -6, "plastic"),
  ("ButtPad", (0.26, 0.38, 0.06), (0, -0.16, 1.67), DARK, -6, "plastic"),
 ]),
 "RV6": (2.0, 0.8, [
  ("Frame", (0.22, 0.30, 0.45), (0, 0.05, 0.25), PERI, 0, "plastic"),
  ("Cylinder", (0.30, 0.28, 0.30), (0, 0.04, 0.0), PERIDK, 0, "plastic"),
  ("Barrel", (0.16, 0.20, 0.85), (0, 0.10, -0.575), PERI, 0, "plastic"),
  ("Rib", (0.08, 0.05, 0.85), (0, 0.225, -0.575), PERI, 0, "plastic"),
  ("Slot1", (0.17, 0.06, 0.10), (0, 0.10, -0.35), PERIDK, 0, "plastic"),
  ("Slot2", (0.17, 0.06, 0.10), (0, 0.10, -0.55), PERIDK, 0, "plastic"),
  ("Slot3", (0.17, 0.06, 0.10), (0, 0.10, -0.75), PERIDK, 0, "plastic"),
  ("FrontSight", (0.04, 0.08, 0.06), (0, 0.27, -0.95), PERI, 0, "plastic"),
  ("Hammer", (0.08, 0.12, 0.10), (0, 0.24, 0.44), PERIDK, 30, "plastic"),
  ("TriggerGuard", (0.06, 0.04, 0.18), (0, -0.13, 0.17), PERIDK, 0, "plastic"),
  ("Grip", (0.20, 0.45, 0.24), (0, -0.22, 0.50), (110, 112, 150), -25, "plastic"),
 ]),
 "P9": (1.4, 0.9, [
  ("Slide", (0.26, 0.26, 1.20), (0, 0.13, -0.10), GREY, 0, "plastic"),
  ("Frame", (0.24, 0.16, 1.00), (0, -0.07, -0.15), BLACK, 0, "plastic"),
  ("Grip", (0.24, 0.55, 0.30), (0, -0.38, 0.33), BLACK, -15, "plastic"),
  ("TriggerGuard", (0.06, 0.05, 0.22), (0, -0.20, 0.02), BLACK, 0, "plastic"),
  ("FrontSight", (0.05, 0.06, 0.05), (0, 0.29, -0.62), BLACK, 0, "plastic"),
  ("RearSight", (0.18, 0.06, 0.06), (0, 0.29, 0.44), BLACK, 0, "plastic"),
 ]),
 "STUN": (1.1, 0.8, [
  ("Body", (0.26, 0.30, 0.90), (0, 0.10, -0.10), YELLOW, 0, "plastic"),
  ("Cartridge", (0.28, 0.32, 0.18), (0, 0.10, -0.46), BLACK, 0, "plastic"),
  ("ProbeL", (0.04, 0.04, 0.04), (-0.07, 0.14, -0.56), STEEL, 0, "plastic"),
  ("ProbeR", (0.04, 0.04, 0.04), (0.07, 0.14, -0.56), STEEL, 0, "plastic"),
  ("Grip", (0.22, 0.45, 0.26), (0, -0.25, 0.22), BLACK, -15, "plastic"),
  ("TriggerGuard", (0.06, 0.04, 0.18), (0, -0.09, -0.02), BLACK, 0, "plastic"),
 ]),
 "SR1": (4.2, 1.0, [
  ("Receiver", (0.28, 0.32, 1.00), (0, 0.05, 0.35), SNAVY, 0, "plastic"),
  ("Barrel", (0.10, 0.10, 1.90), (0, 0.10, -1.10), DARK, 0, "plastic"),
  ("Brake", (0.16, 0.16, 0.18), (0, 0.10, -2.01), DARK, 0, "plastic"),
  ("Forend", (0.26, 0.26, 0.90), (0, -0.02, -0.55), SSLATE, 0, "plastic"),
  ("ScopeTube", (0.18, 0.18, 1.00), (0, 0.42, 0.30), BLACK, 0, "plastic"),
  ("ScopeBell", (0.26, 0.26, 0.18), (0, 0.42, -0.27), BLACK, 0, "plastic"),
  ("Lens", (0.20, 0.20, 0.02), (0, 0.42, -0.37), CYAN, 0, "neon"),
  ("Eyepiece", (0.22, 0.22, 0.12), (0, 0.42, 0.84), BLACK, 0, "plastic"),
  ("MountFront", (0.08, 0.14, 0.08), (0, 0.27, 0.05), BLACK, 0, "plastic"),
  ("MountRear", (0.08, 0.14, 0.08), (0, 0.27, 0.60), BLACK, 0, "plastic"),
  ("Bolt", (0.20, 0.06, 0.06), (0.17, 0.12, 0.70), STEEL, 0, "plastic"),
  ("Grip", (0.20, 0.42, 0.22), (0, -0.30, 0.82), DARK, -15, "plastic"),
  ("Mag", (0.16, 0.30, 0.24), (0, -0.22, 0.35), DARK, 0, "plastic"),
  ("TriggerGuard", (0.06, 0.04, 0.20), (0, -0.16, 0.62), DARK, 0, "plastic"),
  ("Stock", (0.24, 0.32, 1.24), (0, -0.08, 1.42), SSLATE, 0, "plastic"),
  ("Cheek", (0.22, 0.10, 0.60), (0, 0.13, 1.40), SSLATE, 0, "plastic"),
  ("ButtPad", (0.26, 0.42, 0.06), (0, -0.10, 2.07), DARK, 0, "plastic"),
 ]),
}
ORDER = ["P9", "STUN", "RV6", "MX", "R12", "K7", "SR1"]

def lin(c):
    out = []
    for v in c:
        v = v / 255.0
        out.append(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4)
    return (out[0], out[1], out[2], 1.0)

mats = {}
def material(colour, kind):
    key = (colour, kind)
    if key in mats:
        return mats[key]
    m = bpy.data.materials.new("M_%s_%d_%d_%d" % (kind, *colour))
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = lin(colour)
    bsdf.inputs["Roughness"].default_value = 0.55
    if kind == "neon":
        bsdf.inputs["Emission Color"].default_value = lin(colour)
        bsdf.inputs["Emission Strength"].default_value = 3.0
    m["rbx_color"] = list(colour)
    m["rbx_kind"] = kind
    mats[key] = m
    return m

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)

coll = bpy.data.collections.new("GUNS")
bpy.context.scene.collection.children.link(coll)
for row, gid in enumerate(ORDER):
    length, height, boxes = GUNS[gid]
    root = bpy.data.objects.new("GUN_" + gid, None)
    root.empty_display_size = 0.2
    root.location = (0.0, 0.0, -row * 1.35)  # stacked top to bottom, side view from +X
    root["rbx_length"] = length
    root["rbx_height"] = height
    coll.objects.link(root)
    for (name, size, pos, colour, pitch, kind) in boxes:
        bpy.ops.mesh.primitive_cube_add(size=1.0)
        ob = bpy.context.active_object
        for c in ob.users_collection:
            c.objects.unlink(ob)
        coll.objects.link(ob)
        ob.name = gid + "_" + name
        ob.parent = root
        # Roblox (x, y, z) -> Blender (x, -z, y); sizes (sx, sy, sz) -> (sx, sz, sy); pitch about X keeps its sign
        ob.location = (pos[0], -pos[2], pos[1])
        ob.scale = (size[0], size[2], size[1])
        ob.rotation_euler = (math.radians(pitch), 0.0, 0.0)
        ob.data.materials.append(material(colour, kind))

scene = bpy.context.scene
cam_data = bpy.data.cameras.new("CAM_main")
cam_data.type = "ORTHO"
cam_data.ortho_scale = 10.5
cam = bpy.data.objects.new("CAM_main", cam_data)
scene.collection.objects.link(cam)
cam.location = (12.0, 0.0, -4.05)
cam.rotation_euler = (math.radians(90), 0.0, math.radians(90))
scene.camera = cam

sun = bpy.data.lights.new("LGT_key", "SUN")
sun.energy = 3.0
key = bpy.data.objects.new("LGT_key", sun)
key.rotation_euler = (math.radians(40), math.radians(20), math.radians(60))
scene.collection.objects.link(key)
fill_d = bpy.data.lights.new("LGT_fill", "SUN")
fill_d.energy = 1.0
fill = bpy.data.objects.new("LGT_fill", fill_d)
fill.rotation_euler = (math.radians(-60), 0.0, math.radians(-120))
scene.collection.objects.link(fill)
world = scene.world or bpy.data.worlds.new("World")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.6, 0.65, 1.0)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6

scene.render.engine = "BLENDER_EEVEE"
scene.render.resolution_x = 1400
scene.render.resolution_y = 1400
target = artifacts.file(name="guns_side.png", media_type="image/png")
scene.render.filepath = str(target.path)
scene.render.image_settings.media_type = "IMAGE"
scene.render.image_settings.file_format = "PNG"
bpy.ops.render.render(write_still=True)
target.publish()
result = {"guns": ORDER, "parts": sum(len(GUNS[g][2]) for g in ORDER)}
