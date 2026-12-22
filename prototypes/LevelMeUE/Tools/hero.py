"""UE study geometry in Blender metres, attached to the existing rigid skin."""
from math import cos, sin, pi
import bmesh
from mathutils import Vector


def refine(mesh):
    materials = {mat.name: i for i, mat in enumerate(mesh.data.materials)}
    for name, rough, metal in [
        ("Hair", .32, 0), ("HairLight", .36, 0), ("Face", .49, 0),
        ("Steel", .29, .84), ("Obsidian", .48, .64), ("Gold", .38, .8),
        ("Leather", .65, 0), ("Crimson", .86, 0), ("Claw", .28, .42),
    ]:
        shader = mesh.data.materials[materials[name]].node_tree.nodes.get("Principled BSDF")
        shader.inputs["Roughness"].default_value = rough
        shader.inputs["Metallic"].default_value = metal
        if name == "Claw":
            shader.inputs["Emission Strength"].default_value = 2.4
        if name == "HairLight":
            shader.inputs["Base Color"].default_value = (.028, .019, .018, 1)
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    weights = bm.verts.layers.deform.active
    head = mesh.vertex_groups["Head"].index
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v[weights].get(head, 0) > .5],
                     context="VERTS")

    def loft(rows, material, bone="Head"):
        previous = None
        for row in rows:
            ring = [bm.verts.new(p) for p in row]
            for v in ring:
                v[weights][mesh.vertex_groups[bone].index] = 1
            if previous:
                for i in range(len(row)):
                    face = bm.faces.new((previous[i-1], previous[i], ring[i], ring[i-1]))
                    face.material_index = materials[material]
                    face.smooth = True
            previous = ring

    def oval(mat, xyz, size, n=12):
        x, y, z = xyz
        a, b, c = size
        rows = []
        for k in range(n + 1):
            t = (k/n - .5) * 3.14
            rows.append([(x+a*cos(t)*cos(i*pi/n), y+b*cos(t)*sin(i*pi/n), z+c*sin(t))
                         for i in range(2*n)])
        loft(rows, mat)

    def strand(points, width, mat, bone="Head"):
        rows = []
        for i, p in enumerate(points):
            direction = Vector(points[min(i+1, len(points)-1)]) - Vector(points[max(i-1, 0)])
            q = direction.to_track_quat("Z", "Y")
            r = width * (.05 + max(0, sin(pi*i/(len(points)-1)))**.55)
            rows.append([Vector(p) + q @ Vector((r*cos(j*pi/3), r*.65*sin(j*pi/3), 0))
                         for j in range(6)])
        loft(rows, mat, bone)

    # Tapered jaw, cheek planes and recessed eye sockets.
    profile = [(1.588,.008,.008,.072),(1.603,.061,.063,.059),(1.639,.092,.094,.039),
               (1.679,.117,.117,.02),(1.72,.133,.137,.006),(1.75,.134,.135,0),
               (1.78,.138,.147,0),(1.84,.137,.143,-.006),(1.917,.098,.116,-.018),
               (1.949,.003,.003,-.02)]
    loft([[(w*cos(i*pi/24), y+d*sin(i*pi/24), z) for i in range(48)]
          for z,w,d,y in profile], "Face")
    oval("Face", (0,0,1.57), (.079,.083,.093))
    oval("Face", (0,.135,1.728), (.016,.022,.048))
    oval("Face", (0,.15,1.708), (.021,.016,.014))
    oval("Hair", (0,-.055,1.841), (.157,.139,.14), 20)
    for side in (-1,1):
        oval("Hair", (side*.112,.009,1.823), (.048,.102,.104), 18)
        oval("Face", (side*.134,0,1.716), (.019,.026,.039))
        oval("Eye", (side*.054,.124,1.746), (.026,.009,.008))
        oval("Hair", (side*.053,.131,1.746), (.007,.003,.008))
        strand([(side*(.022+.066*t),.148-.038*t,1.773+.009*sin(pi*t))
                for t in [i/10 for i in range(11)]], .006, "Hair")
        strand([(side*.042*t,.139-.005*t,1.665+.006*t*t)
                for t in [i/10 for i in range(11)]], .003, "Leather")
        for i in range(44):
            f = i/43
            points = []
            for j in range(14):
                t = j/13
                x = side*(.003+.143*f + (.08-.063*f)*t*t + .014*sin(6*t+i*.3)*t)
                y = -.096+.262*t-.23*f*f*t+.032*sin(pi*t)
                z = 1.895+.074*sin(pi*(t+.12))-.103*f-.047*t+.016*cos(i*4)
                points.append((x,y,z))
            strand(points,.017 if i%4 else .009,"HairLight" if i%4==0 else "Hair")
        for j in range(3):
            for offset in (-1,1):
                strand([(side*(.35+.013*j)+offset*.086*t,
                         (.148+.023*j)*(.99-.26*t*t),1.367+.086*j+.038*t)
                        for t in [i/8 for i in range(9)]],.005,"Gold",
                       "RightArm" if side==1 else "LeftArm")
    for j in range(3):
        strand([(.398+.115*t,.193-.067*t*t,.824+.095*j+.068*t+.009*sin(13*t))
                for t in [i/14 for i in range(15)]], .006, "Claw", "RightFore")
    bm.normal_update()
    bm.to_mesh(mesh.data)
    bm.free()
