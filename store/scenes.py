"""Renders the store art. Usage: blender -b -P scenes.py -- <scene> <output.png>"""
import bpy, math, random, sys
from mathutils import Matrix, Vector
scene_name, output = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
random.seed(87)

def rgb(r, g, b):
    return tuple((c / 255 / 12.92) if c / 255 <= 0.04045 else ((c / 255 + 0.055) / 1.055) ** 2.4 for c in (r, g, b))
MINT, RED, AMBER, IVORY = rgb(119, 247, 226), rgb(255, 73, 46), rgb(255, 190, 80), rgb(240, 228, 205)

def material(color, glow=0.0, alpha=1.0, rough=0.55):
    m = bpy.data.materials.new("m")
    m.use_nodes = True
    n = m.node_tree.nodes["Principled BSDF"]
    n.inputs["Base Color"].default_value = (*color, 1)
    n.inputs["Roughness"].default_value = rough
    n.inputs["Alpha"].default_value = alpha
    if glow:
        n.inputs["Emission Color"].default_value = (*color, 1)
        n.inputs["Emission Strength"].default_value = min(glow, 1 + glow * 0.06)  # Higher values wash the colour out
    if alpha < 1 and hasattr(m, "surface_render_method"):
        m.surface_render_method = "BLENDED"
    return m

def box(size, matrix, mat, bevel=0.05):
    bpy.ops.mesh.primitive_cube_add(size=1)
    o = bpy.context.object
    o.matrix_world = matrix @ Matrix.Diagonal((*size, 1))
    o.data.materials.append(mat)
    if bevel:
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments = bevel, 3
    return o

T, R = Matrix.Translation, Matrix.Rotation
def at(x, y, z): return T(Vector((x, y, z)))
def rx(a): return R(a, 4, "X")
def ry(a): return R(a, 4, "Y")
def rz(a): return R(a, 4, "Z")

def figure(base, kind="paul", lean=0, side=0, armL=0.2, armR=1.45, spreadL=0, spreadR=0, legL=0, legR=0, crouch=0, head=0, turn=0, gun="pistol", echo=False):
    """Block character, about 5.3 units tall, facing -Y. Angles in radians, positive arms point forward."""
    if echo:
        ghost = material(rgb(110, 205, 255), 1.1, 0.36)
        edge = material(rgb(190, 240, 255), 3.0, 0.8)
        shirt = skin = trousers = glove = hair = ghost
        metal, stripe = edge, edge
    else:
        body = {"paul": IVORY, "guard": rgb(58, 100, 142), "brawler": rgb(196, 58, 50), "boss": rgb(190, 104, 30)}[kind]
        shirt, skin = material(body), material(rgb(222, 164, 122))
        trousers = material(rgb(44, 54, 78) if kind == "paul" else tuple(c * 0.5 for c in body))
        glove, hair, metal = material(rgb(110, 62, 36)), material(rgb(56, 34, 24)), material(rgb(30, 34, 42), rough=0.25)
        stripe = material({"paul": RED, "guard": MINT, "brawler": AMBER, "boss": RED}[kind], 5)
    hip = 2 - crouch
    upper = base @ at(0, 0, hip) @ ry(side) @ rx(lean)
    box((2, 1.1, 2), upper @ at(0, 0, 1), shirt)
    box((2.05, 1.15, 0.16), upper @ at(0, 0, 0.12 if kind == "paul" else 1.35), stripe, 0)
    top = upper @ at(0, 0, 2.05) @ rz(turn) @ rx(head)
    box((1.2, 1.2, 1.2), top @ at(0, 0, 0.6), skin, 0.12)
    if not echo:
        dark = material(rgb(22, 20, 26))
        for x in (-0.26, 0.26):
            box((0.15, 0.05, 0.24), top @ at(x, -0.6, 0.66), stripe if kind != "paul" else dark, 0.02)
            box((0.32, 0.06, 0.08), top @ at(x, -0.61, 0.88) @ ry(0.22 if x < 0 else -0.22), hair, 0.01)
        box((0.36, 0.05, 0.07), top @ at(0, -0.6, 0.27), dark, 0.01)
    if kind == "paul":
        box((1.3, 1.3, 0.42), top @ at(0, 0.04, 1.18), hair, 0.1)
        box((1.3, 0.4, 0.9), top @ at(0, 0.5, 0.8), hair, 0.1)
    else:
        box((1.32, 1.6, 0.36), top @ at(0, -0.14, 1.2), metal if kind == "boss" else trousers, 0.08)
    for sign, arm, spread in ((-1, armL, spreadL), (1, armR, spreadR)):
        j = upper @ at(sign * 1.42, 0, 1.75) @ ry(-sign * spread) @ rx(-arm)
        box((0.8, 0.9, 1.55), j @ at(0, 0, -0.55), shirt)
        box((0.74, 0.84, 0.5), j @ at(0, 0, -1.55), glove)
        if sign == 1 and gun:
            length = {"pistol": 1.35, "long": 2.6}[gun]
            box((0.26, 0.36, length), j @ at(0, 0.2, -1.8 - length / 2), metal, 0.03)
            box((0.24, 0.55, 0.32), j @ at(0, -0.1, -1.95), metal, 0.03)
            box((0.08, 0.08, 0.1), j @ at(0, 0.42, -1.75 - length), material(RED, 8), 0)
        if sign == -1 and kind == "paul" and not echo:
            box((0.86, 0.96, 0.16), j @ at(0, 0, -1.2), material(rgb(214, 164, 58), rough=0.2), 0.03)
    for sign, leg in ((-1, legL), (1, legR)):
        j = base @ at(sign * 0.5, 0, hip) @ ry(side) @ rx(-leg)
        box((0.95, 1, 2), j @ at(0, 0, -1), trousers)
        box((0.97, 1.15, 0.4), j @ at(0, -0.08, -1.82), hair)

def static(center, color, count, spread):
    white, tint = material((1, 1, 1), 4), material(color, 5)
    for _ in range(count):
        p = Vector(center) + Vector((random.gauss(0, spread), random.gauss(0, spread * 0.4), random.gauss(0, spread * 0.75)))
        box((random.uniform(0.3, 1.7), 0.07, random.uniform(0.05, 0.13)), T(p), white if random.random() < 0.45 else tint, 0)

def tracer(a, b, color, width=0.1):
    a, b = Vector(a), Vector(b)
    d = b - a
    box((width, d.length, width), T((a + b) / 2) @ d.to_track_quat("Y", "Z").to_matrix().to_4x4(), material(color, 9), 0)

def docks(wall, floor, accent, second, walls=True, city=True):
    box((400, 400, 1), at(0, 0, -0.5), material(floor, rough=0.22), 0)
    line = material(accent, 1.6)
    for i in range(-12, 13):
        box((0.06, 300, 0.02), at(i * 8, 0, 0.01), line, 0)
        box((300, 0.06, 0.02), at(0, i * 8, 0.01), line, 0)
    if walls:
        for sign in (-1, 1):
            for k in range(4):
                h = 11 + (k * 5 + sign) % 4 * 1.5
                x, y = sign * (17 + k * 2.5), 8 + k * 17
                box((8, 15, h), at(x, y, h / 2), material(wall, rough=0.4), 0.1)
                box((8.2, 15.2, 0.3), at(x, y, h), material(accent, 6), 0)
                box((8.2, 15.2, 0.24), at(x, y, 1), material(second, 6), 0)
    if city:
        for i in range(26):
            x, h = -130 + i * 10.5, random.uniform(10, 34)
            box((8.5, 6, h), at(x, 120, h / 2), material(tuple(c * 0.35 for c in wall)), 0)
            for _ in range(3):
                box((random.uniform(1.5, 6), 0.3, 0.7), at(x, 116.8, random.uniform(3, h - 2)), material(random.choice((accent, second)), 3), 0)
        steel = material(tuple(c * 0.12 for c in wall))
        for x, s in ((-46, 1), (52, -1)):
            box((2, 2, 46), at(x, 95, 23), steel, 0)
            box((40, 1.8, 1.8), at(x + s * 12, 95, 46) @ ry(-s * 0.2), steel, 0)
            box((0.3, 0.3, 20), at(x + s * 27, 95, 40), steel, 0)
            box((1.4, 1.4, 1.4), at(x, 95, 47), material(RED, 12), 0)

def crate(x, y, a, wall, accent):
    box((4, 4, 3.4), at(x, y, 1.7) @ rz(a), material(wall), 0.08)
    box((4.1, 4.1, 0.24), at(x, y, 3.0) @ rz(a), material(accent, 6), 0)

def light(kind, location, target, color, energy, size=6):
    data = bpy.data.lights.new("l", kind)
    data.color, data.energy = color, energy
    if kind == "AREA":
        data.size = size
    o = bpy.data.objects.new("l", data)
    scene.collection.objects.link(o)
    o.location = location
    o.rotation_euler = (Vector(target) - Vector(location)).to_track_quat("-Z", "Y").to_euler()

def camera(location, target, lens, roll=0):
    data = bpy.data.cameras.new("c")
    data.lens, data.clip_end = lens, 1000
    o = bpy.data.objects.new("c", data)
    scene.collection.objects.link(o)
    o.matrix_world = T(Vector(location)) @ (Vector(target) - Vector(location)).to_track_quat("-Z", "Y").to_matrix().to_4x4() @ rz(roll)
    scene.camera = o

SUNSET = (rgb(72, 54, 104), rgb(38, 28, 66), rgb(255, 82, 60), MINT)
VIOLET = (rgb(62, 44, 108), rgb(24, 18, 54), rgb(200, 100, 255), rgb(140, 255, 170))
size = (1920, 1080)
if scene_name == "icon":
    size = (1024, 1024)
    docks(*SUNSET, walls=False, city=False)
    figure(at(0.55, 0, 0) @ rz(-0.3), armR=2.55, spreadR=0.12, armL=0.5, spreadL=0.1, lean=0.05, turn=0.2)
    figure(at(-1.75, 1.9, 0.15) @ rz(-0.3), armR=2.55, spreadR=0.12, armL=0.5, spreadL=0.1, lean=0.05, turn=0.2, echo=True)
    camera((-0.6, -9.6, 3.3), (-0.05, 0, 4.35), 52, 0.05)
    light("AREA", (-5, 9, 9), (0, 0, 3), rgb(255, 120, 60), 2600)
    light("AREA", (6, -7, 6), (0, 0, 3.4), rgb(255, 214, 180), 700)
    light("AREA", (-7, -5, 3), (0, 0, 3), rgb(90, 220, 255), 650)
elif scene_name == "dive":
    docks(*SUNSET)
    pose = dict(lean=1.05, armR=1.95, spreadR=0.1, armL=2.7, spreadL=0.55, head=-0.95, turn=0.4, legL=-1.25, legR=-0.85)
    figure(at(2.6, -1.5, 2.6) @ rz(-1.0) @ ry(-0.12), **pose)
    figure(at(8.2, 2.6, 1.7) @ rz(-1.0) @ ry(-0.12), echo=True, **pose)
    for i, (y, z) in enumerate(((-3.4, 5.4), (-1, 2.0), (1.5, 6.4))):
        tracer((-12 + i * 2, y, z), (-7.5 + i * 2, y, z), AMBER, 0.12)
    crate(-10, 7, 0.4, SUNSET[0], MINT)
    crate(13, 5, -0.3, SUNSET[0], MINT)
    camera((-2.5, -15.5, 2.0), (1.2, 0, 4.0), 34, -0.05)
    light("AREA", (0, 14, 12), (2, 0, 3), rgb(255, 120, 60), 5200, 10)
    light("AREA", (-7, -10, 7), (2, -1, 4), rgb(255, 220, 190), 1500)
    light("AREA", (9, -7, 2), (2, -1, 3), rgb(90, 220, 255), 1100)
elif scene_name == "echo":
    docks(*SUNSET)
    figure(at(-2.7, -2.4, 0) @ rz(1.15), armR=1.5, armL=1.35, spreadL=-0.45, legL=0.45, legR=-0.4, turn=-0.35)
    figure(at(-5.4, 0.8, 0) @ rz(0.95), armR=1.5, armL=1.35, spreadL=-0.45, legL=0.45, legR=-0.4, echo=True)
    figure(at(6.4, 3.0, 0) @ rz(-1.05), kind="guard", armR=1.35, armL=1.2, legL=-0.3, legR=0.4, gun="long")
    figure(at(4.2, -0.4, 0) @ rz(-1.2), kind="brawler", armR=2.5, armL=1.1, lean=-0.35, legL=0.5, legR=-0.4, gun=None)
    static((4.8, -0.6, 3.6), AMBER, 70, 1.35)
    tracer((0.4, -2.7, 3.65), (3.6, -1.0, 3.9), AMBER)
    tracer((-2.2, 0.2, 3.7), (5.4, 2.3, 3.6), rgb(150, 225, 255))
    crate(11.5, 5, 0.3, SUNSET[0], MINT)
    crate(-11.5, 6, -0.4, SUNSET[0], MINT)
    camera((0.2, -14.5, 2.9), (0.2, 0, 3.75), 34, 0.03)
    light("AREA", (0, 14, 12), (0, 0, 3), rgb(255, 120, 60), 4600, 10)
    light("AREA", (-6, -11, 7), (0, 0, 3), rgb(255, 220, 190), 1500)
    light("AREA", (9, -8, 4), (3, 0, 3), rgb(110, 200, 255), 900)
elif scene_name == "stealth":
    docks(*VIOLET)
    figure(at(-4.2, -3.2, 0) @ rz(1.7), crouch=0.95, lean=0.35, armR=1.1, armL=0.7, legL=0.9, legR=-0.75, head=-0.15, turn=-0.45)
    figure(at(4.6, 4.5, 0) @ rz(0.75), kind="guard", armR=1.0, armL=0.9, gun="long", legL=0.35, legR=-0.3)
    figure(at(9.5, 13, 0) @ rz(-0.6), kind="guard", armR=1.0, armL=0.9, gun="long")
    blades = [material(tuple(c * f for c in VIOLET[3]), 0.12) for f in (0.16, 0.28, 0.45)]
    for _ in range(420):
        x, y, h = random.uniform(-11, 0.6), random.uniform(-6.8, 0.5), random.uniform(1.4, 3.1)
        if abs(x + 4.2) < 1.8 and y < -2.4:
            h *= 0.55
        box((0.09, 0.32, h), at(x, y, h / 2) @ rz(random.uniform(0, 3)) @ rx(random.uniform(-0.2, 0.2)), random.choice(blades), 0)
    bpy.ops.mesh.primitive_cone_add(vertices=64, radius1=2.3, radius2=0.15, depth=8.6)
    cone = bpy.context.object
    start, end = Vector((4.2, 3.7, 4.6)), Vector((-1.6, -0.4, 0.5))
    cone.matrix_world = T((start + end) / 2) @ (start - end).to_track_quat("Z", "Y").to_matrix().to_4x4()
    cone.data.materials.append(material(rgb(255, 226, 150), 0.5, 0.09))
    crate(-12, 5, 0.3, VIOLET[0], VIOLET[3])
    camera((-1.2, -13.6, 3.5), (0.3, 0, 3.2), 32, 0.03)
    light("AREA", (0, 16, 12), (0, 0, 3), rgb(190, 90, 255), 4200, 10)
    light("AREA", (-9, -9, 6), (-4, -3, 2), rgb(255, 224, 190), 1000)
    light("AREA", (9, -7, 5), (4, 3, 3), rgb(120, 200, 255), 1100)

world = bpy.data.worlds.new("w")
scene.world = world
world.use_nodes = True
background = world.node_tree.nodes.get("Background") or world.node_tree.nodes.new("ShaderNodeBackground")
background.inputs[0].default_value = (0.10, 0.07, 0.2, 1)
background.inputs[1].default_value = 0.8
engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
scene.eevee.taa_render_samples = 64
if hasattr(scene.eevee, "use_raytracing"):
    scene.eevee.use_raytracing = True
scene.view_settings.view_transform = "Standard"
scene.render.film_transparent = True
scene.render.resolution_x, scene.render.resolution_y = size
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.filepath = output
bpy.ops.render.render(write_still=True)
