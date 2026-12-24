"""
Blender 4.0 procedural sculptor for The Slaughter~out!? Retrogame's (v0.5).
Exports proportional stylized anatomical 3D GLB rigs and detailed environment props
facing +Y in Blender so Godot (glTF Y-up) receives them facing -Z (Godot forward).
"""
import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

OUT_CHARS = "/home/antigravity/the-slaughter-out/assets/models/characters"
OUT_PROPS = "/home/antigravity/the-slaughter-out/assets/models/props"
os.makedirs(OUT_CHARS, exist_ok=True)
os.makedirs(OUT_PROPS, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, roughness=0.55, metallic=0.0, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if emission is not None and emission_strength > 0.0:
            bsdf.inputs["Emission Color"].default_value = (emission[0], emission[1], emission[2], 1.0)
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def make_empty(name, loc=(0, 0, 0), parent=None):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    if parent:
        obj.parent = parent
    return obj


def finish_mesh(name, bm, mat, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, smooth=True):
    mesh = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = smooth
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = rot
    if mat:
        obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    return obj


def loft(name, rings, mat, segs=16, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, cap_bottom=True, cap_top=True, smooth=True):
    """
    rings: list of (z, rx, ry, ox, oy) tuples.
    Creates a smooth sculpted organic volume with elliptical cross-sections.
    """
    bm = bmesh.new()
    all_rings = []
    for (z, rx, ry, ox, oy) in rings:
        verts = []
        for i in range(segs):
            ang = (i / segs) * math.tau
            vx = ox + math.cos(ang) * rx
            vy = oy + math.sin(ang) * ry
            verts.append(bm.verts.new((vx, vy, z)))
        all_rings.append(verts)

    for r in range(len(all_rings) - 1):
        r0 = all_rings[r]
        r1 = all_rings[r + 1]
        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))

    if cap_bottom and len(all_rings[0]) >= 3:
        bm.faces.new(list(reversed(all_rings[0])))
    if cap_top and len(all_rings[-1]) >= 3:
        bm.faces.new(all_rings[-1])

    return finish_mesh(name, bm, mat, loc=loc, rot=rot, parent=parent, smooth=smooth)


def curved_tube(name, points, radii, mat, segs=10, parent=None, smooth=True):
    bm = bmesh.new()
    rings = []
    n = len(points)
    for idx in range(n):
        p = Vector(points[idx])
        if idx < n - 1:
            t = (Vector(points[idx + 1]) - p).normalized()
        else:
            t = (p - Vector(points[idx - 1])).normalized()
        up = Vector((0, 0, 1)) if abs(t.z) < 0.92 else Vector((1, 0, 0))
        side = t.cross(up).normalized()
        ortho = side.cross(t).normalized()
        r = radii[idx]
        ring = []
        for i in range(segs):
            ang = (i / segs) * math.tau
            offset = (side * math.cos(ang) + ortho * math.sin(ang)) * r
            ring.append(bm.verts.new(p + offset))
        rings.append(ring)
    for idx in range(n - 1):
        r0, r1 = rings[idx], rings[idx + 1]
        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    return finish_mesh(name, bm, mat, parent=parent, smooth=smooth)


def beveled_box(name, size, mat, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, bevel=0.015, smooth=False):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2, affect='EDGES', clamp_overlap=True)
    return finish_mesh(name, bm, mat, loc=loc, rot=rot, parent=parent, smooth=smooth)


def add_sculpted_head(parent, skin_mat, scale=1.0, eye_mat=None, brow_mat=None, grin_mat=None, skull_mode=False):
    # Cranium + jaw sculpted silhouette (faces +Y)
    rings = [
        (-0.11 * scale, 0.075 * scale, 0.095 * scale, 0.0, 0.028 * scale),  # chin
        (-0.04 * scale, 0.112 * scale, 0.125 * scale, 0.0, 0.018 * scale),  # jaw
        (0.03 * scale, 0.128 * scale, 0.138 * scale, 0.0, 0.008 * scale),   # cheeks
        (0.09 * scale, 0.126 * scale, 0.142 * scale, 0.0, 0.002 * scale),   # brow
        (0.16 * scale, 0.118 * scale, 0.134 * scale, 0.0, -0.008 * scale),  # forehead
        (0.22 * scale, 0.072 * scale, 0.088 * scale, 0.0, -0.012 * scale),  # crown
    ]
    head = loft("HeadMesh", rings, skin_mat, segs=18, parent=parent)
    if not skull_mode:
        # Nose bridge sculpted ridge
        beveled_box("Nose", (0.036 * scale, 0.048 * scale, 0.068 * scale), skin_mat,
                    loc=(0, 0.128 * scale, 0.028 * scale), rot=(-0.22, 0, 0), parent=parent, bevel=0.01, smooth=True)
    # Recessed eyes
    if eye_mat:
        for sx in (-0.048, 0.048):
            beveled_box("Eye_" + ("L" if sx < 0 else "R"),
                        (0.036 * scale, 0.024 * scale, 0.024 * scale),
                        eye_mat, loc=(sx * scale, 0.124 * scale, 0.062 * scale),
                        rot=(0, 0, 0.08 if sx < 0 else -0.08), parent=parent, bevel=0.006, smooth=True)
    if brow_mat:
        for sx in (-0.052, 0.052):
            beveled_box("Brow_" + ("L" if sx < 0 else "R"),
                        (0.058 * scale, 0.022 * scale, 0.016 * scale),
                        brow_mat, loc=(sx * scale, 0.132 * scale, 0.086 * scale),
                        rot=(0, 0, -0.14 if sx < 0 else 0.14), parent=parent, bevel=0.004)
    if grin_mat:
        beveled_box("Grin", (0.12 * scale, 0.030 * scale, 0.028 * scale),
                    grin_mat, loc=(0, 0.118 * scale, -0.032 * scale), parent=parent, bevel=0.007, smooth=True)
    return head


def add_sculpted_boot(parent, mat_upper, mat_sole, loc=(0, 0, -0.38), scale=1.0):
    # Boot upper + sculpted sole facing +Y
    loft("BootUpper", [
        (-0.08 * scale, 0.068 * scale, 0.105 * scale, 0.0, 0.028 * scale),
        (-0.01 * scale, 0.066 * scale, 0.095 * scale, 0.0, 0.022 * scale),
        (0.09 * scale, 0.062 * scale, 0.072 * scale, 0.0, 0.0),
    ], mat_upper, segs=12, loc=loc, parent=parent)
    beveled_box("BootSole", (0.145 * scale, 0.275 * scale, 0.048 * scale),
                mat_sole, loc=(loc[0], loc[1] + 0.045 * scale, loc[2] - 0.092 * scale),
                parent=parent, bevel=0.014, smooth=False)


def add_katana_mesh(parent, glow_col=(0.82, 0.92, 1.0), loc=(0.02, 0.08, -0.34), rot=(0.3, 0, 0)):
    k = make_empty("Katana", loc=loc, parent=parent)
    k.rotation_euler = rot
    hilt_mat = make_mat("KatanaHilt", (0.09, 0.07, 0.08), roughness=0.75)
    guard_mat = make_mat("KatanaTsuba", (0.82, 0.68, 0.24), roughness=0.22, metallic=0.92)
    blade_mat = make_mat("KatanaBlade", (0.84, 0.88, 0.95), roughness=0.12, metallic=0.96, emission=glow_col, emission_strength=0.45)
    loft("Hilt", [(-0.24, 0.020, 0.026, 0, 0), (0.0, 0.022, 0.028, 0, 0)], hilt_mat, segs=10, loc=(0, -0.10, 0), rot=(math.pi / 2, 0, 0), parent=k)
    loft("Tsuba", [(-0.012, 0.068, 0.052, 0, 0), (0.012, 0.068, 0.052, 0, 0)], guard_mat, segs=14, loc=(0, 0.14, 0), rot=(math.pi / 2, 0, 0), parent=k)
    # Curved sleek blade extending forward along +Y
    pts = [(0, 0.15, 0), (0, 0.48, 0.012), (0, 0.82, 0.036), (0, 1.12, 0.068)]
    bm = bmesh.new()
    rings = []
    for i, (x, y, z) in enumerate(pts):
        w = 0.008 if i < 3 else 0.002
        h = 0.036 * (1.0 - i * 0.20)
        rings.append([
            bm.verts.new((x - w, y, z - h * 0.5)),
            bm.verts.new((x + w, y, z - h * 0.5)),
            bm.verts.new((x + w * 0.6, y, z + h * 0.5)),
            bm.verts.new((x - w * 0.6, y, z + h * 0.5)),
        ])
    for r in range(len(rings) - 1):
        for i in range(4):
            ni = (i + 1) % 4
            bm.faces.new((rings[r][i], rings[r][ni], rings[r + 1][ni], rings[r + 1][i]))
    bm.faces.new(rings[-1])
    finish_mesh("Blade", bm, blade_mat, parent=k, smooth=False)
    return k


def add_conical_hat(parent, color, loc=(0, 0, 0.22), radius=0.46, height=0.22):
    mat = make_mat("ConicalHat", color, roughness=0.72)
    loft("ConicalHat", [
        (0.0, radius, radius, 0, 0),
        (height * 0.45, radius * 0.52, radius * 0.52, 0, 0),
        (height, 0.03, 0.03, 0, 0),
    ], mat, segs=22, loc=loc, parent=parent, smooth=False)


def build_base_humanoid(name, cfg):
    """
    Creates an articulated multi-joint stylized hero rig with separated:
    BodyPivot -> HeadPivot, LeftArm -> LeftForearm, RightArm -> RightForearm,
    LeftLeg -> LeftShin, RightLeg -> RightShin.
    """
    root = make_empty("Rig_" + name, (0, 0, 0))
    body = make_empty("BodyPivot", (0, 0, 0.96), parent=root)

    w_scale = cfg.get("width", 1.0)
    h_scale = cfg.get("height", 1.0)

    top_mat = cfg["top_mat"]
    pants_mat = cfg["pants_mat"]
    skin_mat = cfg["skin_mat"]
    accent_mat = cfg.get("accent_mat", pants_mat)
    boot_mat = cfg.get("boot_mat", make_mat("Boot", (0.09, 0.10, 0.12), roughness=0.38, metallic=0.15))
    sole_mat = make_mat("Sole", (0.04, 0.04, 0.05), roughness=0.65)

    # Sculpted V-taper torso
    torso_rings = [
        (-0.18 * h_scale, 0.17 * w_scale, 0.125 * w_scale, 0, 0),     # hips/pelvis
        (-0.04 * h_scale, 0.155 * w_scale, 0.115 * w_scale, 0, 0.005), # waist
        (0.14 * h_scale, 0.215 * w_scale, 0.145 * w_scale, 0, 0.015),  # ribs
        (0.32 * h_scale, 0.245 * w_scale, 0.152 * w_scale, 0, 0.01),   # chest/lats
        (0.41 * h_scale, 0.195 * w_scale, 0.130 * w_scale, 0, 0.0),    # trapezius/collar
        (0.46 * h_scale, 0.088 * w_scale, 0.082 * w_scale, 0, 0.0),    # neck base
    ]
    loft("Torso", torso_rings, top_mat, segs=18, parent=body)

    # Waist belt/band
    loft("Belt", [
        (-0.10 * h_scale, 0.168 * w_scale, 0.124 * w_scale, 0, 0.004),
        (-0.04 * h_scale, 0.165 * w_scale, 0.122 * w_scale, 0, 0.004),
    ], accent_mat, segs=16, parent=body)

    # Neck
    loft("Neck", [
        (0.44 * h_scale, 0.068, 0.068, 0, 0.005),
        (0.55 * h_scale, 0.064, 0.066, 0, 0.008),
    ], skin_mat, segs=12, parent=body)

    # Head pivot
    head = make_empty("HeadPivot", (0, 0.012, 0.64 * h_scale), parent=body)

    # Arms + Forearms (multi-joint!)
    arm_mat = cfg.get("arm_mat", skin_mat)
    forearm_mat = cfg.get("forearm_mat", skin_mat)
    hand_mat = cfg.get("hand_mat", skin_mat)

    l_arm = make_empty("LeftArm", (-0.285 * w_scale, 0.0, 0.34 * h_scale), parent=body)
    r_arm = make_empty("RightArm", (0.285 * w_scale, 0.0, 0.34 * h_scale), parent=body)
    for side_tag, arm_node, sgn in (("L", l_arm, -1), ("R", r_arm, 1)):
        # Deltoid cap + bicep
        loft("UpperArm_" + side_tag, [
            (-0.26 * h_scale, 0.056 * w_scale, 0.058 * w_scale, 0, 0),
            (-0.09 * h_scale, 0.072 * w_scale, 0.072 * w_scale, 0, 0),
            (0.03 * h_scale, 0.088 * w_scale, 0.088 * w_scale, -sgn * 0.01, 0),
            (0.09 * h_scale, 0.055 * w_scale, 0.058 * w_scale, -sgn * 0.03, 0),
        ], arm_mat, segs=12, parent=arm_node)
        fa = make_empty(("Left" if sgn < 0 else "Right") + "Forearm", (0, 0, -0.27 * h_scale), parent=arm_node)
        loft("Forearm_" + side_tag, [
            (-0.26 * h_scale, 0.044 * w_scale, 0.048 * w_scale, 0, 0.008),
            (-0.10 * h_scale, 0.062 * w_scale, 0.062 * w_scale, 0, 0.004),
            (0.02 * h_scale, 0.054 * w_scale, 0.056 * w_scale, 0, 0),
        ], forearm_mat, segs=12, parent=fa)
        beveled_box("Fist_" + side_tag, (0.095 * w_scale, 0.115 * w_scale, 0.095 * w_scale),
                    hand_mat, loc=(0, 0.015, -0.30 * h_scale), parent=fa, bevel=0.024, smooth=True)

    # Legs + Shins (multi-joint!)
    l_leg = make_empty("LeftLeg", (-0.112 * w_scale, 0.0, -0.14 * h_scale), parent=body)
    r_leg = make_empty("RightLeg", (0.112 * w_scale, 0.0, -0.14 * h_scale), parent=body)
    for side_tag, leg_node in (("L", l_leg), ("R", r_leg)):
        loft("Thigh_" + side_tag, [
            (-0.38 * h_scale, 0.078 * w_scale, 0.082 * w_scale, 0, 0.012),
            (-0.16 * h_scale, 0.108 * w_scale, 0.112 * w_scale, 0, 0.005),
            (0.05 * h_scale, 0.118 * w_scale, 0.118 * w_scale, 0, 0.0),
        ], pants_mat, segs=14, parent=leg_node)
        shin = make_empty(("Left" if side_tag == "L" else "Right") + "Shin", (0, 0, -0.38 * h_scale), parent=leg_node)
        loft("Calf_" + side_tag, [
            (-0.34 * h_scale, 0.062 * w_scale, 0.066 * w_scale, 0, 0.0),
            (-0.16 * h_scale, 0.088 * w_scale, 0.095 * w_scale, 0, -0.01),
            (0.02 * h_scale, 0.078 * w_scale, 0.082 * w_scale, 0, 0.01),
        ], pants_mat, segs=14, parent=shin)
        add_sculpted_boot(shin, boot_mat, sole_mat, loc=(0, 0, -0.36 * h_scale), scale=w_scale)

    return root, body, head, l_arm, r_arm, l_leg, r_leg


def export_glb(filepath):
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format='GLB',
        export_yup=True,
        export_apply=False,
        export_materials='EXPORT',
    )
    print(f"Exported: {filepath}")


def build_all_characters():
    # 1. Nastysean (Streetwear Rushdown)
    clear_scene()
    skin = make_mat("SkinWarm", (0.83, 0.64, 0.50), roughness=0.58)
    tee = make_mat("WhiteTee", (0.90, 0.92, 0.94), roughness=0.72)
    cargo = make_mat("OrangeCargo", (0.88, 0.36, 0.08), roughness=0.68)
    gold = make_mat("GoldChain", (0.98, 0.78, 0.24), roughness=0.18, metallic=0.95)
    beanie = make_mat("Beanie", (0.08, 0.09, 0.11), roughness=0.88)
    dark_eye = make_mat("DarkEye", (0.05, 0.05, 0.06), roughness=0.2)
    straw = make_mat("Straw", (0.92, 0.78, 0.32), roughness=0.65)
    root, body, head, l_arm, r_arm, l_leg, r_leg = build_base_humanoid("nastysean", {
        "top_mat": tee, "pants_mat": cargo, "skin_mat": skin, "accent_mat": make_mat("BeltDark", (0.10, 0.10, 0.12), roughness=0.5),
        "arm_mat": tee, "forearm_mat": skin, "hand_mat": skin,
        "boot_mat": make_mat("SneakerBlk", (0.10, 0.11, 0.14), roughness=0.4),
    })
    add_sculpted_head(head, skin, eye_mat=dark_eye, brow_mat=beanie)
    # Sculpted beanie with folded cuff
    loft("BeanieDome", [(0.08, 0.132, 0.148, 0, -0.01), (0.16, 0.128, 0.142, 0, -0.012), (0.24, 0.08, 0.095, 0, -0.018), (0.28, 0.02, 0.025, 0, -0.024)], beanie, segs=18, parent=head)
    loft("BeanieCuff", [(0.065, 0.140, 0.155, 0, -0.01), (0.125, 0.140, 0.155, 0, -0.01)], beanie, segs=18, parent=head)
    # Wheat straw
    curved_tube("WheatStraw", [(0.04, 0.12, -0.03), (0.11, 0.24, -0.05), (0.16, 0.32, -0.04)], [0.006, 0.005, 0.009], straw, segs=6, parent=head)
    # Cuban link gold chain
    curved_tube("GoldChain", [(-0.12, 0.04, 0.40), (-0.09, 0.15, 0.28), (0.0, 0.17, 0.23), (0.09, 0.15, 0.28), (0.12, 0.04, 0.40)], [0.018, 0.020, 0.022, 0.020, 0.018], gold, segs=8, parent=body)
    # Cargo pockets
    for leg_node, sgn in ((l_leg, -1), (r_leg, 1)):
        beveled_box("Pocket", (0.048, 0.13, 0.16), cargo, loc=(sgn * 0.11, 0.01, -0.18), parent=leg_node, bevel=0.012)
    export_glb(os.path.join(OUT_CHARS, "nastysean.glb"))

    # 2. SansQlv (Heavy Grappler / Hooded Shadow)
    clear_scene()
    hoodie = make_mat("HoodieDark", (0.07, 0.09, 0.09), roughness=0.84)
    void = make_mat("VoidFace", (0.02, 0.02, 0.025), roughness=0.95)
    grin = make_mat("PaleGrin", (0.72, 1.0, 0.80), roughness=0.18, emission=(0.35, 1.0, 0.55), emission_strength=3.2)
    wraps = make_mat("Bandages", (0.68, 0.72, 0.68), roughness=0.86)
    bone = make_mat("BoneSpike", (0.90, 0.94, 0.88), roughness=0.28, emission=(0.25, 1.0, 0.48), emission_strength=0.9)
    root, body, head, l_arm, r_arm, l_leg, r_leg = build_base_humanoid("sansqlv", {
        "width": 1.22, "height": 1.06,
        "top_mat": hoodie, "pants_mat": make_mat("CargoDark", (0.11, 0.13, 0.13), roughness=0.82),
        "skin_mat": void, "arm_mat": hoodie, "forearm_mat": wraps, "hand_mat": wraps,
        "accent_mat": make_mat("SlugBelt", (0.14, 0.22, 0.16), roughness=0.55),
    })
    add_sculpted_head(head, void, scale=1.05, grin_mat=grin, skull_mode=True)
    # Deep oversized cowl hood
    loft("HoodCowl", [
        (-0.08, 0.21, 0.20, 0, -0.02),
        (0.05, 0.20, 0.22, 0, -0.03),
        (0.18, 0.19, 0.20, 0, -0.04),
        (0.28, 0.12, 0.14, 0, -0.06),
        (0.32, 0.03, 0.04, 0, -0.09),
    ], hoodie, segs=18, parent=head)
    # Emerging bone spikes container (can be toggled in Godot for Awakening/Slam!)
    spikes = make_empty("BoneSpikes", (0, 0, 0), parent=body)
    curved_tube("SpikeL", [(-0.22, -0.04, 0.34), (-0.36, -0.10, 0.56), (-0.42, -0.14, 0.78)], [0.055, 0.032, 0.008], bone, segs=8, parent=spikes)
    curved_tube("SpikeR", [(0.22, -0.04, 0.34), (0.36, -0.10, 0.56), (0.42, -0.14, 0.78)], [0.055, 0.032, 0.008], bone, segs=8, parent=spikes)
    curved_tube("SpikeSpine", [(0, -0.12, 0.24), (0, -0.26, 0.44), (0, -0.34, 0.64)], [0.048, 0.028, 0.007], bone, segs=8, parent=spikes)
    export_glb(os.path.join(OUT_CHARS, "sansqlv.glb"))

    # 3. Aledez (Agile Gun-Kata Zoner)
    clear_scene()
    skin = make_mat("SkinAledez", (0.82, 0.63, 0.48), roughness=0.56)
    tank = make_mat("TankWhite", (0.92, 0.92, 0.96), roughness=0.68)
    vest = make_mat("VestDark", (0.14, 0.12, 0.20), roughness=0.55)
    denim = make_mat("DenimBlue", (0.16, 0.26, 0.46), roughness=0.78)
    visor = make_mat("PlasmaVisor", (0.08, 0.05, 0.12), roughness=0.08, metallic=0.88, emission=(0.78, 0.32, 1.0), emission_strength=2.8)
    gun_metal = make_mat("GunMetal", (0.16, 0.18, 0.24), roughness=0.22, metallic=0.92)
    plasma = make_mat("PlasmaCore", (0.85, 0.38, 1.0), roughness=0.08, emission=(0.85, 0.38, 1.0), emission_strength=4.8)
    hair = make_mat("HairDark", (0.10, 0.09, 0.09), roughness=0.78)
    root, body, head, l_arm, r_arm, l_leg, r_leg = build_base_humanoid("aledez", {
        "width": 0.94, "height": 1.01,
        "top_mat": tank, "pants_mat": denim, "skin_mat": skin,
        "arm_mat": skin, "forearm_mat": skin, "hand_mat": skin,
        "accent_mat": vest, "boot_mat": tank,
    })
    add_sculpted_head(head, skin, brow_mat=hair)
    # Layered jacket vest lapels
    for sx in (-1, 1):
        beveled_box("Lapel", (0.10, 0.08, 0.42), vest, loc=(sx * 0.14, 0.09, 0.14), rot=(0, 0, sx * 0.08), parent=body, bevel=0.015)
    # Sculpted hair & wrap visor
    loft("HairCap", [(0.10, 0.132, 0.148, 0, -0.01), (0.20, 0.138, 0.148, 0, 0.01), (0.25, 0.09, 0.10, 0, 0.01)], hair, segs=16, parent=head)
    beveled_box("Visor", (0.25, 0.055, 0.064), visor, loc=(0, 0.135, 0.062), parent=head, bevel=0.012, smooth=True)
    # Sleek sculpted plasma pistol attached to right forearm
    r_fa = r_arm.children[1]
    pg = make_empty("PlasmaGun", (0, 0.05, -0.32), parent=r_fa)
    beveled_box("Receiver", (0.068, 0.34, 0.095), gun_metal, loc=(0, 0.12, 0), parent=pg, bevel=0.012)
    beveled_box("Barrel", (0.042, 0.22, 0.055), gun_metal, loc=(0, 0.34, 0.018), parent=pg, bevel=0.008)
    beveled_box("Grip", (0.052, 0.08, 0.15), gun_metal, loc=(0, -0.01, -0.09), rot=(0.24, 0, 0), parent=pg, bevel=0.01)
    loft("Coil", [(-0.08, 0.026, 0.026, 0, 0), (0.08, 0.026, 0.026, 0, 0)], plasma, segs=12, loc=(0, 0.22, 0.02), rot=(math.pi / 2, 0, 0), parent=pg)
    export_glb(os.path.join(OUT_CHARS, "aledez.glb"))

    # 4. Manuelito El Cabron (Occultist / Flowing Cloak)
    clear_scene()
    cloak = make_mat("CloakObsidian", (0.07, 0.07, 0.12), roughness=0.74)
    rune = make_mat("RuneBlue", (0.24, 0.64, 1.0), roughness=0.10, emission=(0.24, 0.64, 1.0), emission_strength=4.2)
    bone = make_mat("SkullBone", (0.90, 0.86, 0.78), roughness=0.42)
    white_eye = make_mat("WhiteEye", (0.94, 0.98, 1.0), roughness=0.12, emission=(0.75, 0.90, 1.0), emission_strength=4.2)
    mullet = make_mat("Mullet", (0.14, 0.10, 0.08), roughness=0.80)
    skin = make_mat("SkinManu", (0.80, 0.62, 0.48), roughness=0.58)
    root, body, head, l_arm, r_arm, l_leg, r_leg = build_base_humanoid("manuelito", {
        "width": 0.98, "height": 1.02,
        "top_mat": cloak, "pants_mat": cloak, "skin_mat": skin,
        "arm_mat": cloak, "forearm_mat": cloak, "hand_mat": skin,
        "accent_mat": rune,
    })
    add_sculpted_head(head, skin, eye_mat=white_eye, brow_mat=mullet)
    # Mullet locks
    loft("MulletTop", [(0.12, 0.138, 0.148, 0, -0.02), (0.22, 0.12, 0.12, 0, -0.02)], mullet, segs=16, parent=head)
    loft("MulletBack", [(-0.22, 0.16, 0.08, 0, -0.14), (-0.04, 0.14, 0.09, 0, -0.12), (0.14, 0.13, 0.09, 0, -0.10)], mullet, segs=14, parent=head)
    # Flowing tattered high-collar cape
    cape = make_empty("CapePivot", (0, -0.10, 0.36), parent=body)
    loft("CapeMesh", [
        (-1.05, 0.48, 0.16, 0, -0.16),
        (-0.55, 0.36, 0.13, 0, -0.10),
        (-0.10, 0.28, 0.11, 0, -0.05),
        (0.16, 0.20, 0.14, 0, 0.0),
    ], cloak, segs=16, parent=cape)
    # Belt goat skull
    beveled_box("GoatSkull", (0.13, 0.10, 0.12), bone, loc=(0.10, 0.14, -0.08), parent=body, bevel=0.025, smooth=True)
    curved_tube("HornL", [(0.05, 0.14, -0.04), (0.02, 0.12, 0.02), (-0.01, 0.08, 0.04)], [0.016, 0.010, 0.004], bone, segs=6, parent=body)
    curved_tube("HornR", [(0.15, 0.14, -0.04), (0.18, 0.12, 0.02), (0.21, 0.08, 0.04)], [0.016, 0.010, 0.004], bone, segs=6, parent=body)
    # Floating rune orb near right hand
    r_fa = r_arm.children[1]
    loft("RuneOrb", [(-0.06, 0.04, 0.04, 0, 0), (0, 0.075, 0.075, 0, 0), (0.06, 0.04, 0.04, 0, 0)], rune, segs=14, loc=(0, 0.10, -0.34), parent=r_fa)
    export_glb(os.path.join(OUT_CHARS, "manuelito.glb"))

    # 5. Sonny Sawjer (Horror Chainsaw Body-Horror)
    clear_scene()
    coat = make_mat("RipCoat", (0.11, 0.05, 0.07), roughness=0.52, metallic=0.14)
    blood_pants = make_mat("BloodPants", (0.38, 0.06, 0.10), roughness=0.44)
    pale = make_mat("PaleSkin", (0.76, 0.66, 0.62), roughness=0.54)
    red_glow = make_mat("RedGlow", (1.0, 0.12, 0.22), roughness=0.10, emission=(1.0, 0.12, 0.22), emission_strength=4.8)
    saw_orange = make_mat("SawOrange", (0.98, 0.34, 0.06), roughness=0.26, metallic=0.42)
    steel = make_mat("SawSteel", (0.76, 0.80, 0.84), roughness=0.18, metallic=0.96)
    flesh = make_mat("HorrorFlesh", (0.32, 0.05, 0.10), roughness=0.24, emission=(0.62, 0.06, 0.14), emission_strength=0.65)
    root, body, head, l_arm, r_arm, l_leg, r_leg = build_base_humanoid("sonny_sawjer", {
        "width": 1.06, "height": 1.07,
        "top_mat": coat, "pants_mat": blood_pants, "skin_mat": pale,
        "arm_mat": coat, "forearm_mat": pale, "hand_mat": pale,
        "accent_mat": red_glow,
    })
    add_sculpted_head(head, pale, eye_mat=red_glow, grin_mat=red_glow, brow_mat=coat)
    # Glowing chest maw teeth
    beveled_box("ChestMaw", (0.28, 0.08, 0.16), red_glow, loc=(0, 0.145, 0.12), parent=body, bevel=0.015)
    # Detailed industrial chainsaw on right forearm
    r_fa = r_arm.children[1]
    cs = make_empty("Chainsaw", (0.02, 0.14, -0.32), parent=r_fa)
    beveled_box("Motor", (0.16, 0.32, 0.20), saw_orange, loc=(0, 0.04, 0.02), parent=cs, bevel=0.028, smooth=True)
    beveled_box("Guard", (0.18, 0.05, 0.24), steel, loc=(0, 0.18, 0.05), parent=cs, bevel=0.008)
    beveled_box("Bar", (0.036, 0.82, 0.13), steel, loc=(0, 0.56, 0.02), parent=cs, bevel=0.008)
    for ti in range(8):
        beveled_box("Tooth_%d" % ti, (0.022, 0.05, 0.04), steel, loc=(0, 0.26 + ti * 0.095, 0.09), rot=(0.4, 0, 0), parent=cs, bevel=0.003)
    # Tentacles
    curved_tube("TentacleL", [(-0.22, -0.10, 0.28), (-0.42, -0.22, 0.52), (-0.54, 0.04, 0.72), (-0.46, 0.28, 0.78)], [0.052, 0.038, 0.024, 0.008], flesh, segs=8, parent=body)
    curved_tube("TentacleR", [(0.22, -0.10, 0.28), (0.44, -0.24, 0.56), (0.56, 0.06, 0.76), (0.46, 0.32, 0.80)], [0.052, 0.038, 0.024, 0.008], flesh, segs=8, parent=body)
    export_glb(os.path.join(OUT_CHARS, "sonny_sawjer.glb"))

    # 6. Mokujin-X (Carved wood Tekken dummy + giant eye + tentacles)
    clear_scene()
    wood = make_mat("MokujinWood", (0.58, 0.38, 0.22), roughness=0.78)
    band = make_mat("BarkBand", (0.36, 0.22, 0.12), roughness=0.86)
    sclera = make_mat("Sclera", (0.94, 0.90, 0.84), roughness=0.14)
    iris = make_mat("IrisRed", (1.0, 0.14, 0.24), roughness=0.08, emission=(1.0, 0.14, 0.24), emission_strength=4.2)
    flesh = make_mat("SporeFlesh", (0.32, 0.06, 0.12), roughness=0.26, emission=(0.55, 0.08, 0.18), emission_strength=0.6)
    root, body, head, l_arm, r_arm, l_leg, r_leg = build_base_humanoid("mokujin", {
        "width": 1.0, "height": 1.0,
        "top_mat": wood, "pants_mat": wood, "skin_mat": wood,
        "arm_mat": wood, "forearm_mat": wood, "hand_mat": band, "accent_mat": band, "boot_mat": band,
    })
    loft("WoodHead", [(-0.14, 0.135, 0.135, 0, 0), (0.14, 0.145, 0.145, 0, 0), (0.24, 0.125, 0.125, 0, 0)], wood, segs=16, parent=head, smooth=False)
    loft("WoodNose", [(0.0, 0.032, 0.032, 0, 0), (0.14, 0.016, 0.016, 0, 0)], band, segs=8, loc=(0, 0.13, 0.04), rot=(-math.pi / 2, 0, 0), parent=head)
    loft("EyeSocket", [(-0.08, 0.13, 0.13, 0, 0), (0.0, 0.16, 0.16, 0, 0), (0.08, 0.12, 0.12, 0, 0)], sclera, segs=16, loc=(-0.24, 0.08, 0.44), parent=body)
    loft("Iris", [(-0.04, 0.06, 0.06, 0, 0), (0.04, 0.06, 0.06, 0, 0)], iris, segs=12, loc=(-0.24, 0.22, 0.44), rot=(math.pi / 2, 0, 0), parent=body)
    curved_tube("Tentacle1", [(0.22, -0.06, 0.28), (0.44, -0.14, 0.56), (0.50, 0.12, 0.72)], [0.05, 0.032, 0.008], flesh, segs=8, parent=body)
    curved_tube("Tentacle2", [(-0.18, -0.10, 0.12), (-0.42, -0.18, 0.30), (-0.46, 0.06, 0.42)], [0.046, 0.028, 0.008], flesh, segs=8, parent=body)
    export_glb(os.path.join(OUT_CHARS, "mokujin.glb"))

    # 7. Vecchio Mihay
    clear_scene()
    robe = make_mat("ElderRobe", (0.24, 0.19, 0.15), roughness=0.84)
    beard = make_mat("ElderBeard", (0.86, 0.84, 0.80), roughness=0.88)
    amber = make_mat("AmberRune", (1.0, 0.62, 0.18), roughness=0.12, emission=(1.0, 0.62, 0.18), emission_strength=4.2)
    staff_w = make_mat("StaffWood", (0.34, 0.22, 0.12), roughness=0.72)
    skin_e = make_mat("SkinElder", (0.76, 0.58, 0.46), roughness=0.65)
    root, body, head, l_arm, r_arm, l_leg, r_leg = build_base_humanoid("vecchio_mihay", {
        "width": 0.96, "height": 0.98,
        "top_mat": robe, "pants_mat": robe, "skin_mat": skin_e,
        "arm_mat": robe, "forearm_mat": robe, "hand_mat": skin_e, "accent_mat": amber,
    })
    add_sculpted_head(head, skin_e, eye_mat=amber, brow_mat=beard)
    loft("RobeSkirt", [(-0.78, 0.36, 0.32, 0, 0), (-0.36, 0.28, 0.24, 0, 0), (-0.06, 0.20, 0.16, 0, 0)], robe, segs=16, parent=body)
    loft("Beard", [(-0.28, 0.03, 0.03, 0, 0.11), (-0.12, 0.09, 0.06, 0, 0.12), (-0.01, 0.10, 0.06, 0, 0.11)], beard, segs=12, parent=head)
    r_fa = r_arm.children[1]
    curved_tube("OwlStaff", [(0.02, 0.12, -0.58), (0.02, 0.12, 0.08), (0.02, 0.14, 0.52), (0.02, 0.08, 0.72)], [0.026, 0.028, 0.032, 0.022], staff_w, segs=8, parent=r_fa)
    loft("StaffOrb", [(-0.08, 0.04, 0.04, 0, 0), (0, 0.09, 0.09, 0, 0), (0.08, 0.04, 0.04, 0, 0)], amber, segs=14, loc=(0.02, 0.16, 0.68), parent=r_fa)
    export_glb(os.path.join(OUT_CHARS, "vecchio_mihay.glb"))

    # 8. Spaventapasseri Slaughterhouse
    clear_scene()
    burlap = make_mat("Burlap", (0.56, 0.45, 0.29), roughness=0.92)
    coat_g = make_mat("ScareCoat", (0.11, 0.16, 0.12), roughness=0.82)
    tox = make_mat("ToxicGreen", (0.22, 1.0, 0.42), roughness=0.10, emission=(0.22, 1.0, 0.42), emission_strength=4.5)
    dark = make_mat("HatBlack", (0.06, 0.07, 0.08), roughness=0.88)
    root, body, head, l_arm, r_arm, l_leg, r_leg = build_base_humanoid("scarecrow_fighter", {
        "width": 0.96, "height": 1.12,
        "top_mat": coat_g, "pants_mat": dark, "skin_mat": burlap,
        "arm_mat": coat_g, "forearm_mat": burlap, "hand_mat": tox, "accent_mat": tox,
    })
    add_sculpted_head(head, burlap, scale=1.08, eye_mat=tox, grin_mat=tox, skull_mode=True)
    # Crooked brimmed scarecrow hat
    loft("Brim", [(0.14, 0.34, 0.34, 0, 0), (0.17, 0.34, 0.34, 0, 0)], dark, segs=18, parent=head)
    loft("Crown", [(0.16, 0.16, 0.16, 0, 0), (0.38, 0.11, 0.11, 0.04, -0.04), (0.50, 0.03, 0.03, 0.10, -0.08)], dark, segs=14, parent=head)
    loft("CoatTails", [(-0.74, 0.34, 0.26, 0, -0.04), (-0.32, 0.26, 0.20, 0, -0.02), (-0.06, 0.19, 0.15, 0, 0)], coat_g, segs=14, parent=body)
    r_fa = r_arm.children[1]
    beveled_box("Claw", (0.06, 0.42, 0.06), tox, loc=(0, 0.24, -0.30), parent=r_fa, bevel=0.01)
    export_glb(os.path.join(OUT_CHARS, "scarecrow_fighter.glb"))

    # 9. Bat-Ronin (Samurai Oscuro)
    clear_scene()
    armor = make_mat("ObsidianArmor", (0.10, 0.11, 0.16), roughness=0.26, metallic=0.88)
    skull = make_mat("SkullVisor", (0.88, 0.86, 0.82), roughness=0.38)
    purple = make_mat("ShadowPurple", (0.64, 0.40, 1.0), roughness=0.10, emission=(0.64, 0.40, 1.0), emission_strength=4.2)
    root, body, head, l_arm, r_arm, l_leg, r_leg = build_base_humanoid("bat_samurai", {
        "width": 1.08, "height": 1.05,
        "top_mat": armor, "pants_mat": armor, "skin_mat": skull,
        "arm_mat": armor, "forearm_mat": armor, "hand_mat": armor, "accent_mat": purple,
    })
    add_sculpted_head(head, skull, eye_mat=purple, skull_mode=True)
    add_conical_hat(head, (0.09, 0.09, 0.14), loc=(0, 0, 0.18), radius=0.52, height=0.24)
    # Tiered samurai pauldrons
    for sx in (-1, 1):
        beveled_box("Pauldron_" + str(sx), (0.24, 0.28, 0.12), armor, loc=(sx * 0.34, 0.0, 0.38), rot=(0, -sx * 0.45, 0), parent=body, bevel=0.02)
        # Curved bat wings
        curved_tube("WingSpar_" + str(sx), [(sx * 0.14, -0.14, 0.32), (sx * 0.56, -0.26, 0.62), (sx * 0.96, -0.16, 0.46)], [0.036, 0.028, 0.012], armor, segs=6, parent=body)
        beveled_box("WingMembrane_" + str(sx), (0.76, 0.04, 0.46), armor, loc=(sx * 0.56, -0.20, 0.36), rot=(0.12, -sx * 0.22, -sx * 0.26), parent=body, bevel=0.006)
    r_fa = r_arm.children[1]
    add_katana_mesh(r_fa, glow_col=(0.64, 0.40, 1.0))
    export_glb(os.path.join(OUT_CHARS, "bat_samurai.glb"))


def build_all_props():
    # 1. Owl Guardian Statue
    clear_scene()
    stone = make_mat("OwlStone", (0.24, 0.22, 0.20), roughness=0.78)
    amber = make_mat("OwlAmber", (1.0, 0.62, 0.18), roughness=0.10, emission=(1.0, 0.62, 0.18), emission_strength=4.5)
    root = make_empty("OwlStatue")
    beveled_box("PlinthBase", (2.6, 2.6, 0.6), stone, loc=(0, 0, 0.3), parent=root, bevel=0.08)
    beveled_box("PlinthTop", (2.0, 2.0, 0.9), stone, loc=(0, 0, 1.05), parent=root, bevel=0.06)
    loft("OwlBody", [
        (1.5, 0.92, 0.82, 0, 0),
        (2.4, 1.18, 0.98, 0, 0.05),
        (3.4, 1.02, 0.88, 0, 0.08),
        (4.1, 0.72, 0.68, 0, 0.04),
    ], stone, segs=18, parent=root)
    # Folded wing ridges
    for sx in (-1, 1):
        beveled_box("Wing", (0.36, 1.1, 2.2), stone, loc=(sx * 0.98, -0.1, 2.8), rot=(0.12, -sx * 0.14, 0), parent=root, bevel=0.12, smooth=True)
        curved_tube("EarTuft", [(sx * 0.38, 0.0, 5.1), (sx * 0.62, 0.08, 5.55), (sx * 0.74, 0.10, 5.85)], [0.18, 0.12, 0.03], stone, segs=8, parent=root)
        loft("Eye", [(-0.08, 0.16, 0.16, 0, 0), (0.08, 0.16, 0.16, 0, 0)], amber, segs=14, loc=(sx * 0.34, 0.78, 4.78), rot=(math.pi / 2, 0, 0), parent=root)
    loft("OwlHead", [(4.0, 0.72, 0.68, 0, 0), (4.7, 0.88, 0.78, 0, 0.06), (5.3, 0.56, 0.52, 0, 0)], stone, segs=18, parent=root)
    curved_tube("Beak", [(0, 0.72, 4.65), (0, 1.08, 4.48), (0, 0.98, 4.22)], [0.20, 0.12, 0.03], stone, segs=8, parent=root)
    export_glb(os.path.join(OUT_PROPS, "owl_statue.glb"))

    # 2. Layered Pine Tree
    clear_scene()
    bark = make_mat("PineBark", (0.28, 0.18, 0.11), roughness=0.88)
    needles = make_mat("PineNeedles", (0.09, 0.22, 0.16), roughness=0.86)
    snow_cap = make_mat("PineSnow", (0.82, 0.88, 0.94), roughness=0.72)
    root = make_empty("PineTree")
    curved_tube("Trunk", [(0, 0, 0), (0.08, 0.04, 1.8), (-0.04, -0.02, 3.8), (0, 0, 5.8)], [0.34, 0.26, 0.18, 0.06], bark, segs=10, parent=root)
    tiers = [(2.0, 2.2, 1.6), (3.1, 1.85, 1.5), (4.1, 1.5, 1.4), (5.0, 1.15, 1.2), (5.8, 0.72, 1.1)]
    for idx, (tz, rad, ht) in enumerate(tiers):
        loft("Tier_" + str(idx), [(0, rad, rad, 0, 0), (ht * 0.45, rad * 0.58, rad * 0.58, 0, 0), (ht, 0.06, 0.06, 0, 0)], needles, segs=10, loc=(0, 0, tz), parent=root, smooth=False)
        loft("Snow_" + str(idx), [(ht * 0.62, rad * 0.46, rad * 0.46, 0, 0), (ht + 0.04, 0.06, 0.06, 0, 0)], snow_cap, segs=10, loc=(0, 0, tz), parent=root, smooth=False)
    export_glb(os.path.join(OUT_PROPS, "pine_tree.glb"))

    # 3. Gothic Sodium-Vapor Streetlamp
    clear_scene()
    iron = make_mat("CastIron", (0.12, 0.14, 0.16), roughness=0.34, metallic=0.88)
    bulb = make_mat("SodiumBulb", (1.0, 0.72, 0.30), roughness=0.1, emission=(1.0, 0.60, 0.16), emission_strength=6.0)
    root = make_empty("StreetLamp")
    loft("Base", [(0, 0.34, 0.34, 0, 0), (0.45, 0.24, 0.24, 0, 0), (1.1, 0.13, 0.13, 0, 0), (5.2, 0.09, 0.09, 0, 0)], iron, segs=12, parent=root)
    curved_tube("Arm", [(0, 0, 5.1), (0, 0.28, 5.65), (0, 0.92, 5.82), (0, 1.38, 5.60)], [0.08, 0.07, 0.06, 0.05], iron, segs=8, parent=root)
    loft("Hood", [(5.32, 0.38, 0.38, 0, 1.38), (5.58, 0.14, 0.14, 0, 1.38)], iron, segs=8, parent=root, smooth=False)
    loft("Bulb", [(5.08, 0.12, 0.12, 0, 1.38), (5.28, 0.18, 0.18, 0, 1.38), (5.34, 0.10, 0.10, 0, 1.38)], bulb, segs=12, parent=root)
    export_glb(os.path.join(OUT_PROPS, "street_lamp.glb"))

    # 4. Armored Off-Road Buggy ("Slug Interceptor")
    clear_scene()
    chassis = make_mat("BuggyArmor", (0.15, 0.18, 0.17), roughness=0.32, metallic=0.78)
    accent = make_mat("BuggyOrange", (0.94, 0.38, 0.08), roughness=0.30, metallic=0.38, emission=(0.94, 0.32, 0.06), emission_strength=0.3)
    glass = make_mat("BuggyGlass", (0.05, 0.12, 0.11), roughness=0.06, metallic=0.92, emission=(0.22, 1.0, 0.43), emission_strength=0.6)
    tire = make_mat("BuggyTire", (0.07, 0.08, 0.09), roughness=0.88)
    rim = make_mat("BuggyRim", (0.64, 0.68, 0.72), roughness=0.22, metallic=0.92)
    root = make_empty("BuggyMesh")
    # Wedge chassis facing +Y
    beveled_box("MainHull", (1.92, 3.65, 0.62), chassis, loc=(0, 0, 0.78), parent=root, bevel=0.10, smooth=True)
    beveled_box("SlopedNose", (1.58, 1.45, 0.38), accent, loc=(0, 1.18, 1.08), rot=(-0.18, 0, 0), parent=root, bevel=0.08, smooth=True)
    beveled_box("IntakeScoop", (0.68, 0.62, 0.24), rim, loc=(0, 1.08, 1.28), parent=root, bevel=0.04)
    beveled_box("Cabin", (1.62, 1.65, 0.68), glass, loc=(0, -0.08, 1.38), rot=(-0.08, 0, 0), parent=root, bevel=0.12, smooth=True)
    # Roll-cage bars
    for sx in (-0.82, 0.82):
        curved_tube("Cage_" + str(sx), [(sx, 0.85, 1.10), (sx, 0.35, 1.78), (sx, -0.92, 1.74), (sx, -1.55, 1.12)], [0.055, 0.055, 0.055, 0.055], accent, segs=8, parent=root)
        beveled_box("FenderF_" + str(sx), (0.38, 1.25, 0.24), chassis, loc=(sx * 1.28, 1.26, 1.04), parent=root, bevel=0.06)
        beveled_box("FenderR_" + str(sx), (0.42, 1.28, 0.24), chassis, loc=(sx * 1.30, -1.24, 1.08), parent=root, bevel=0.06)
        curved_tube("Exhaust_" + str(sx), [(sx * 0.65, -1.4, 0.86), (sx * 0.68, -2.02, 0.94)], [0.11, 0.14], rim, segs=10, parent=root)
    # Rear spoiler wing
    beveled_box("SpoilerWing", (2.28, 0.48, 0.09), accent, loc=(0, -1.72, 1.68), rot=(0.14, 0, 0), parent=root, bevel=0.02)
    for sx in (-0.75, 0.75):
        beveled_box("SpoilerStrut", (0.09, 0.22, 0.56), chassis, loc=(sx, -1.62, 1.38), parent=root, bevel=0.015)
    export_glb(os.path.join(OUT_PROPS, "buggy.glb"))

    # 5. Fortified Nuclear Bunker Entrance
    clear_scene()
    b_conc = make_mat("BunkerConcrete", (0.28, 0.31, 0.30), roughness=0.78)
    b_dark = make_mat("BlastSteel", (0.14, 0.17, 0.18), roughness=0.34, metallic=0.86)
    b_haz = make_mat("HazardYellow", (0.94, 0.68, 0.12), roughness=0.45, metallic=0.25)
    b_green = make_mat("BunkerGlow", (0.22, 1.0, 0.43), roughness=0.12, emission=(0.22, 1.0, 0.43), emission_strength=4.5)
    root = make_empty("BunkerEntrance")
    beveled_box("BunkerBase", (8.8, 6.2, 3.6), b_conc, loc=(0, 0, 1.8), parent=root, bevel=0.16)
    loft("BunkerDome", [(3.5, 4.4, 3.1, 0, 0), (4.5, 3.8, 2.7, 0, 0), (5.0, 2.4, 1.8, 0, 0)], b_conc, segs=10, parent=root, smooth=False)
    for sx in (-3.6, 3.6):
        beveled_box("Buttress_" + str(sx), (1.1, 3.4, 3.8), b_conc, loc=(sx, 2.2, 1.6), rot=(0.32, 0, 0), parent=root, bevel=0.08)
        beveled_box("Vent_" + str(sx), (1.2, 0.6, 1.0), b_dark, loc=(sx, 3.1, 2.2), parent=root, bevel=0.04)
    beveled_box("DoorFrame", (3.6, 0.7, 3.0), b_haz, loc=(0, 3.1, 1.5), parent=root, bevel=0.06)
    beveled_box("BlastDoor", (2.8, 0.5, 2.55), b_dark, loc=(0, 3.25, 1.28), parent=root, bevel=0.08)
    loft("DoorWheel", [(-0.08, 0.42, 0.42, 0, 0), (0.08, 0.42, 0.42, 0, 0)], b_haz, segs=12, loc=(0.55, 3.56, 1.3), rot=(math.pi / 2, 0, 0), parent=root)
    beveled_box("BeaconStrip", (3.0, 0.16, 0.18), b_green, loc=(0, 3.48, 2.86), parent=root, bevel=0.02)
    curved_tube("RadioMast", [(2.8, -1.2, 4.2), (2.8, -1.2, 7.6), (2.8, -1.2, 9.2)], [0.10, 0.06, 0.025], b_dark, segs=8, parent=root)
    loft("MastTip", [(-0.12, 0.12, 0.12, 0, 0), (0.12, 0.12, 0.12, 0, 0)], b_green, segs=10, loc=(2.8, -1.2, 9.3), parent=root)
    export_glb(os.path.join(OUT_PROPS, "bunker_entrance.glb"))

    # 6. Gothic-Industrial SlaughterHouse Citadel
    clear_scene()
    s_wall = make_mat("CitadelStone", (0.11, 0.12, 0.15), roughness=0.72, metallic=0.18)
    s_iron = make_mat("CitadelIron", (0.07, 0.08, 0.10), roughness=0.36, metallic=0.82)
    s_red = make_mat("CrimsonWin", (1.0, 0.12, 0.22), roughness=0.10, emission=(1.0, 0.12, 0.22), emission_strength=5.2)
    root = make_empty("SlaughterHouseCitadel")
    beveled_box("MainHall", (24.0, 12.0, 16.0), s_wall, loc=(0, 0, 8.0), parent=root, bevel=0.22)
    loft("PitchedRoof", [(0, 13.0, 7.4, 0, 0), (4.8, 12.2, 1.4, 0, 0)], s_iron, segs=4, loc=(0, 0, 16.0), rot=(0, 0, math.pi / 4), parent=root, smooth=False)
    for sx in (-10.0, -5.0, 5.0, 10.0):
        beveled_box("Buttress_" + str(sx), (1.6, 3.2, 14.5), s_iron, loc=(sx, 6.2, 7.25), rot=(0.08, 0, 0), parent=root, bevel=0.12)
    for sx in (-7.2, 7.2):
        loft("Stack_" + str(sx), [(0, 1.8, 1.8, 0, 0), (14.0, 1.25, 1.25, 0, 0)], s_iron, segs=12, loc=(sx, -2.5, 16.0), parent=root)
        loft("StackGlow_" + str(sx), [(0, 1.32, 1.32, 0, 0), (0.8, 1.32, 1.32, 0, 0)], s_red, segs=12, loc=(sx, -2.5, 29.8), parent=root)
    for wx in (-7.0, 0.0, 7.0):
        beveled_box("Win_" + str(wx), (2.2, 0.4, 5.0), s_red, loc=(wx, 6.1, 10.2), parent=root, bevel=0.06)
        beveled_box("WinFrame_" + str(wx), (2.8, 0.6, 0.45), s_iron, loc=(wx, 6.2, 7.55), parent=root, bevel=0.05)
    beveled_box("GrandArch", (6.2, 1.8, 6.4), s_iron, loc=(0, 6.4, 3.2), parent=root, bevel=0.16)
    beveled_box("ArchVoid", (4.2, 0.8, 5.2), s_red, loc=(0, 6.9, 2.6), parent=root, bevel=0.08)
    export_glb(os.path.join(OUT_PROPS, "slaughterhouse_citadel.glb"))

    # 7. Lattice Radio Tower with Parabolic Dish
    clear_scene()
    r_steel = make_mat("TowerSteel", (0.28, 0.32, 0.36), roughness=0.38, metallic=0.86)
    r_box = make_mat("RadioCabinet", (0.20, 0.24, 0.25), roughness=0.52, metallic=0.45)
    r_red = make_mat("TowerBeacon", (1.0, 0.16, 0.26), roughness=0.10, emission=(1.0, 0.16, 0.26), emission_strength=5.2)
    root = make_empty("RadioTower")
    beveled_box("EqBox", (2.2, 1.6, 1.8), r_box, loc=(0, 0, 0.9), parent=root, bevel=0.08)
    for sx in (-0.95, 0.95):
        for sy in (-0.95, 0.95):
            curved_tube("Leg_%d_%d" % (int(sx * 10), int(sy * 10)),
                        [(sx, sy, 0.0), (sx * 0.65, sy * 0.65, 5.5), (sx * 0.32, sy * 0.32, 11.2)],
                        [0.09, 0.075, 0.055], r_steel, segs=6, parent=root)
    for hz in (2.5, 5.0, 7.5, 9.8):
        s = 1.9 - hz * 0.11
        beveled_box("Brace_" + str(hz), (s, s, 0.12), r_steel, loc=(0, 0, hz), parent=root, bevel=0.02)
    loft("Dish", [(0.0, 0.18, 0.18, 0, 0), (0.38, 1.15, 1.15, 0, 0)], r_steel, segs=16, loc=(0, 0.88, 7.8), rot=(-1.22, 0, 0), parent=root, smooth=False)
    curved_tube("Antenna", [(0, 0, 11.0), (0, 0, 13.8)], [0.06, 0.025], r_steel, segs=6, parent=root)
    loft("BeaconOrb", [(-0.18, 0.18, 0.18, 0, 0), (0.18, 0.18, 0.18, 0, 0)], r_red, segs=12, loc=(0, 0, 13.9), parent=root)
    export_glb(os.path.join(OUT_PROPS, "radio_tower.glb"))

    # 8. Shattered Concrete Highway Ruin with Rebar
    clear_scene()
    c_conc = make_mat("RuinConcrete", (0.34, 0.36, 0.38), roughness=0.84)
    c_rebar = make_mat("RustRebar", (0.36, 0.18, 0.12), roughness=0.65, metallic=0.80)
    root = make_empty("ConcreteRuin")
    beveled_box("Footing", (3.2, 3.2, 0.9), c_conc, loc=(0, 0, 0.45), parent=root, bevel=0.10)
    beveled_box("Column", (1.9, 1.7, 6.4), c_conc, loc=(0, 0, 3.8), parent=root, bevel=0.12)
    beveled_box("BrokenDeck", (5.4, 2.8, 0.95), c_conc, loc=(0.6, 0, 7.2), rot=(0.06, 0.16, 0), parent=root, bevel=0.10)
    for rx in (-1.4, -0.4, 0.8, 1.8):
        curved_tube("Rebar_" + str(rx), [(rx + 1.8, 0.0, 7.2), (rx + 2.8, 0.15, 7.45), (rx + 3.4, 0.25, 7.0)], [0.04, 0.035, 0.025], c_rebar, segs=6, parent=root)
    export_glb(os.path.join(OUT_PROPS, "concrete_ruin.glb"))

    # 9. Industrial Hazard Oil Barrel (Explosive RigidBody3D)
    clear_scene()
    o_red = make_mat("BarrelRed", (0.78, 0.12, 0.14), roughness=0.38, metallic=0.65)
    o_band = make_mat("BarrelHazard", (0.96, 0.72, 0.10), roughness=0.40, metallic=0.30, emission=(0.96, 0.52, 0.08), emission_strength=0.45)
    o_rim = make_mat("BarrelSteel", (0.34, 0.36, 0.38), roughness=0.30, metallic=0.90)
    root = make_empty("OilBarrel")
    loft("Drum", [(-0.56, 0.37, 0.37, 0, 0), (0.56, 0.37, 0.37, 0, 0)], o_red, segs=18, parent=root)
    loft("HazardBand", [(-0.14, 0.378, 0.378, 0, 0), (0.14, 0.378, 0.378, 0, 0)], o_band, segs=18, parent=root)
    for rz in (-0.54, -0.22, 0.22, 0.54):
        loft("Rim_" + str(rz), [(rz - 0.028, 0.395, 0.395, 0, 0), (rz + 0.028, 0.395, 0.395, 0, 0)], o_rim, segs=18, parent=root)
    export_glb(os.path.join(OUT_PROPS, "oil_barrel.glb"))

    # 10. Framed Wooden Supply Crate (Breakable RigidBody3D)
    clear_scene()
    w_plank = make_mat("CrateWood", (0.52, 0.34, 0.18), roughness=0.82)
    w_frame = make_mat("CrateFrame", (0.34, 0.22, 0.11), roughness=0.86)
    w_iron = make_mat("CrateBracket", (0.20, 0.22, 0.24), roughness=0.32, metallic=0.88)
    root = make_empty("WoodenCrate")
    beveled_box("Core", (1.06, 1.06, 1.06), w_plank, loc=(0, 0, 0), parent=root, bevel=0.03)
    for s in (-0.54, 0.54):
        beveled_box("BraceX_" + str(s), (1.16, 0.12, 0.14), w_frame, loc=(0, s, 0.48), parent=root, bevel=0.015)
        beveled_box("BraceY_" + str(s), (1.16, 0.12, 0.14), w_frame, loc=(0, s, -0.48), parent=root, bevel=0.015)
        beveled_box("Diag_" + str(s), (1.32, 0.09, 0.12), w_frame, loc=(0, s, 0), rot=(0, 0.78, 0), parent=root, bevel=0.015)
    for sx in (-0.52, 0.52):
        for sy in (-0.52, 0.52):
            for sz in (-0.52, 0.52):
                beveled_box("Brk_%d_%d_%d" % (int(sx * 10), int(sy * 10), int(sz * 10)),
                            (0.14, 0.14, 0.14), w_iron, loc=(sx, sy, sz), parent=root, bevel=0.015)
    export_glb(os.path.join(OUT_PROPS, "wooden_crate.glb"))


if __name__ == "__main__":
    build_all_characters()
    build_all_props()
    print("=== ALL GLB ASSETS EXPORTED SUCCESSFULLY ===")
