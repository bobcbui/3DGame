"""Original timber houses, riverside arcade and stairs for Moon Bridge."""

import math
import random
import sys

import bpy

from mathutils import Vector

from estate_harbor_town import cedar, endgrain, export, foliage, glass, iron, lime, oak, on_side, roof, shade, timber, window, window_box
from estate_inn_warehouse import cask, crate, rounded_door
from estate_market_gallery import hanging_ivy, wall_roof
from estate_moon_streets import leaded_diamonds, lower_walls, market_ashlar, market_slate, slate_courses
from estate_old_town import masonry_ring
from estate_woodland import OAK_BARK, bark_tube
import estate_craft as craft
from princess_estate import beam, box, loft, mat, mesh, point


linen = mat("Cream linen with warm woven borders", "e4d6bd", .94, glow=.021)
linen_edge = mat("Amber binding on the linen canopy", "b78d66", .95)
lit_glass = mat("Moonbridge amber glass", "efbb7d", .42, .05)
inn_slate = [mat("Sawn slate of the Moonbridge gables " + shade, shade, .78)
             for shade in ("456b8c", "4c7192", "517599", "3b6284")]
trough_blossoms = [mat("Violet window flowers " + tone, tone, .81, glow=.021)
                   for tone in ("966bb3", "b98dd4", "c9a7e2")]
for paint in trough_blossoms:
    paint.use_backface_culling = False
linen.use_backface_culling = False
canopy = mat("Moonbridge oak foliage", "ffffff", .82)
leaf_attribute = canopy.node_tree.nodes.new("ShaderNodeVertexColor")
leaf_attribute.layer_name = "Leaf pigment"
canopy.node_tree.links.new(leaf_attribute.outputs["Color"], canopy.node_tree.nodes.get("Principled BSDF").inputs["Base Color"])


def export_house(name):
    for part in bpy.context.scene.objects:
        if part.type != "MESH" or not any(paint in (oak, cedar, endgrain) for paint in part.data.materials):
            continue
        vertices = part.data.vertices
        spans = [max(v.co[axis] for v in vertices) - min(v.co[axis] for v in vertices) for axis in range(3)]
        length = max(range(3), key=spans.__getitem__)
        uv = part.data.uv_layers.new(name="UVMap")
        for face in part.data.polygons:
            width = max((i for i in range(3) if i != length), key=lambda i: spans[i] * (1 - abs(face.normal[i])))
            for corner in face.loop_indices:
                location = vertices[part.data.loops[corner].vertex_index].co
                uv.data[corner].uv = (location[width], location[length])
    export(name)


def upper_wall(width, depth, bottom, top, windows, glass_paint=glass, planters=True):
    face = depth / 2
    box("Jettied plaster storey", (0, (bottom + top) / 2, 0),
        (width, top - bottom, depth), lime[0], .068)
    for z in (-face, face):
        for y in (bottom + .10, top - .13):
            box("Carved oak beam across the storey", (0, y, z), (width + .18, .22, .23), oak, .029)
        for sign in (-1, 1):
            end = sign * (width / 2 - .08)
            box("Jettied corner post", (end, (bottom + top) / 2, z), (.23, top - bottom, .24), oak, .029)
            timber("Diagonal bracing in end panels", (end, top - .34, z),
                   (end - sign * .84, bottom + .27, z), .15, .16)
    # The back and gable ends face the walk along the water. Give them their own
    # bays instead of repeating the entrance, and leave the quay edge clear.
    for angle, span, distance in ((math.pi,width,face),(math.pi*.5,depth,width*.5),(-math.pi*.5,depth,width*.5)):
        before = set(bpy.context.scene.objects)
        for sign in (-1,1):
            x = sign*span*.243
            if bottom < 5:
                box("Recess lining",(x,1.60,distance-.125),(1.29,1.61,.392),oak,.012)
                window(x,1.62,distance+.078,1.01,1.29,False,glass_paint)
                craft.awning(x,2.82,distance+.122,1.91)
            if top-bottom>2.2:
                y = .5*(bottom+top)
                window(x,y,distance+.071,1.1,1.43,False,glass_paint)
                craft.planter(x,y-.78,distance+.335,1.47)
                for k in (-1,1):
                    box("Upright",(x+k*.79,y,distance+.058),(.118,top-bottom,.12),oak)
        craft.turn_since(before,angle)
    for x in windows:
        middle = (bottom + top) / 2 + .17
        window(x, middle, face + .086, 1.02, 1.42, False, glass_paint)
        leaded_diamonds(x, middle - .42, face + .214, 1.06, 1.51)
        if planters:
            window_box(x, middle - .87, face + .34, 1.44, 414 + round(x * 8))
        for sign in (-1, 1):
            post = x + sign * .87
            box("Post beside the leaded window", (post, (bottom + top) / 2, face),
                (.15, top - bottom - .09, .16), oak, .024)
        for sign in (-1, 1):
            box("Rafter end beneath the jetty", (x + sign * .48, bottom - .13, face - .16),
                (.15, .18, .61), cedar, .024)


def arch_window(x, y, z, width, height, glass_paint=glass):
    window(x, y, z, width, height, False, glass_paint)
    leaded_diamonds(x, y - height * .29, z + .218, width, height)


def sill_braces(left, right, y, z):
    for a, b in ((left, right), (right, left)):
        timber("Crossed timber bracing below the sash", (a, y, z), (b, y + .64, z), .101, .10)


def swept_slate_roof(x, y, z, width, depth, rise, camber):
    def slope(side, t, end):
        return x + side * width * .5 * (1 - t), y + rise * t - 4 * camber * t * (1 - t), z + end * depth * .5

    stations = (0, .15, .34, .55, .77, 1)
    for side in (-1, 1):
        deck = [point(*slope(side, t, end)) for t in stations for end in (-1, 1)]
        panels = [(i, i + 1, i + 3, i + 2) for i in range(0, len(deck) - 2, 2)]
        mesh("Sweep of the roof sheathing", deck, [face[::-1] for face in panels] if side > 0 else panels, inn_slate[0])
        for end in (-1, 1):
            edge = [slope(side, t, end) for t in stations]
            gable = [point(x, y, edge[0][2]), *[point(*p) for p in edge]]
            face = tuple(range(len(gable)))
            mesh("Plaster infill along the swept edge", gable, [face if side == end else face[::-1]], lime[0])
            for start, stop in zip(edge, edge[1:]):
                beam("Oiled bargeboard following the curved slate", start, stop, .14, oak, 8)
        outer = [slope(side, 0, end) for end in (-1, 1)]
        beam("Continuous fascia under the first row of slate", *outer, .145, oak, 9)
    for end in (-1, 1):
        across = z + end * (depth * .5 + .045)
        timber("Attic tie beam", (x - width * .47, y + .08, across),
               (x + width * .47, y + .08, across), .19, .16)
        timber("Attic king post", (x, y + .10, across), (x, y + rise - .08, across), .17, .14)
        for side in (-1, 1):
            timber("Diagonal brace following the lifting gable", (x + side * width * .367, y + .19, across),
                   (x + side * width * .224, y + rise * .38, across), .137, .105)
    slate_courses(x, y, z, width, depth, rise, inn_slate, camber)
    beam("Lapped slate at the ridge", (x, y + rise + .063, z - depth * .504),
         (x, y + rise + .063, z + depth * .504), .112, inn_slate[2], 9)


def inn_chimney(x, z, base):
    for course in range(13):
        y = base + course * .372
        box("Hammered limestone chimney course", (x, y, z),
            (.94, .354, 1.07), market_ashlar[(course * 3) % 4], .037)
        side = (-1) ** course
        box("Recess between two chimney headers", (x + side * .14, y, z + .534),
            (.020, .313, .007), market_ashlar[3], .003)
    for y, width, depth in ((base + 4.77, 1.14, 1.27), (base + 4.94, 1.27, 1.38)):
        box("Corbelled limestone coping below the flue", (x, y, z),
            (width, .15, depth), market_ashlar[1], .025)
    for side in (-1, 1):
        box("Raised lip around the dark chimney flue", (x + side * .48, base + 5.10, z),
            (.18, .19, 1.14), market_ashlar[0], .025)
        box("Short lip of the chimney flue", (x, base + 5.10, z + side * .49),
            (.94, .19, .16), market_ashlar[0], .025)


def shed_roof(width, back, front, high, low, tilt):
    def surface(x, t, relief=0.0):
        return x, low + (high - low) * t - tilt * x + relief, front + (back - front) * t

    half = width / 2
    corners = [point(*surface(x, t)) for x, t in ((-half, 0), (half, 0), (half, 1), (-half, 1))]
    mesh("Slate canopy roof boards", corners, [(0, 1, 2, 3), (3, 2, 1, 0)], oak)
    rng = random.Random(6035)
    rows = max(4, round((front - back) / .24))
    columns = round(width / .35)
    vertices, faces, indices = [], [], []
    for row in range(rows):
        for col in range(columns + row % 2):
            left = -width / 2 + (col - .5 * (row % 2)) * width / columns
            right = min(width / 2, left + width / columns) - .012
            left = max(-width / 2, left) + .013
            if right - left < .09:
                continue
            start = len(vertices)
            relief = rng.uniform(.032, .061)
            foot, head = (row - .12) / rows, (row + 1.10) / rows
            notch = min(.046, (right - left) * .18)
            rim = [(left, foot + .09 / rows, relief), (left + notch, foot, relief),
                   (right - notch, foot + rng.uniform(-.03, .03) / rows, relief),
                   (right, foot + .11 / rows, relief), (right - .02, head, .023), (left + .02, head, .024)]
            vertices.extend(point(*surface(x, t, h)) for x, t, h in rim)
            vertices.extend(point(*surface(x, t, h - .038)) for x, t, h in rim[:4])
            tile_faces = [(0, 1, 2, 3, 4, 5), (6, 7, 1, 0), (7, 8, 2, 1), (8, 9, 3, 2)]
            faces.extend(tuple(start + i for i in face) for face in tile_faces)
            indices.extend([rng.choices(range(len(market_slate)), weights=(45, 34, 10, 11))[0]] * len(tile_faces))
    roof_tiles = mesh("Overlapping slate from the eave to the wall", vertices, faces, market_slate[0])
    for paint in market_slate[1:]:
        roof_tiles.data.materials.append(paint)
    for face, index in zip(roof_tiles.data.polygons, indices):
        face.material_index = index
    timber("Continuous oak fascia", surface(-half, 0), surface(half, 0), .20, .20)
    for x in (-width * .42, -width * .14, width * .16, width * .42):
        edge_y = low - tilt * x
        timber("Mortised rafter", surface(x, 1, -.105), surface(x, 0, -.105), .17, .16)
        timber("Knee brace under the riverside eave", (x, edge_y - .98, back),
               (x, edge_y - .18, front - .15), .22, .20)
        box("Pegs at the eave's mortise", (x, edge_y - .24, front - .127), (.080, .080, .18), endgrain, .014)


def flower_trough(x, y, z, width, seed):
    window_box(x, y, z, width, seed)
    for side in (-1, 1):
        timber("Chamfered window-box corbel", (x + side * width * .36, y - .43, z - .24),
               (x + side * width * .36, y - .09, z + .16), .15, .15)
    rng = random.Random(seed)
    verts, faces, colors = [], [], []
    for i in range(59):
        across = rng.uniform(-width * .48, width * .48)
        trail = rng.uniform(.14, .45) if i % 4 == 0 else rng.uniform(-.26, .11)
        cx, cy, cz = x + across, y + .37 - trail, z + rng.uniform(.02, .26) + max(trail, 0) * .34
        skew = rng.uniform(-.68, .68)
        r = rng.uniform(.075, .142)
        for petal in range(5):
            theta = math.tau * petal / 5 + skew
            a, b = math.cos(theta), math.sin(theta)
            first = len(verts)
            for reach, spread, fold in ((.08, 0, 0), (.68, -.31, .21), (1.03, -.12, .43),
                                        (1.04, .21, .33), (.63, .34, .24)):
                dy, dx = r * (reach * b + spread * a), r * (reach * a - spread * b)
                verts.append(point(cx + dx, cy + dy * .83, cz + r * fold - dy * .42))
            faces.append(tuple(range(first, first + 5)))
            colors.append(rng.choices((0, 1, 2), weights=(31, 56, 13))[0])
    flowers = mesh("Layered violet flowers cascading out of the window trough", verts, faces, trough_blossoms[0], True)
    for paint in trough_blossoms[1:]:
        flowers.data.materials.append(paint)
    for face, color in zip(flowers.data.polygons, colors):
        face.material_index = color


def climbing_ivy(x, z):
    rng = random.Random(952)
    for stem, reach in enumerate((3.5, 4.4, 5.45, 6.12)):
        phase = stem * 1.72

        def shoot(t):
            return x + .23 * stem + .25 * math.sin(3.3 * t + phase), .32 + t * reach, z + .11 * math.sin(4.0 * t)

        trail = [(*shoot(t / 24), .027 - .019 * t / 24, .027 - .019 * t / 24) for t in range(25)]
        loft("Curving ivy shoot rising along the western masonry", trail, oak, 6)
        verts, faces = [], []
        for node in range(30):
            sx, sy, sz = shoot((node + .44) / 30)
            side = 1 if node % 2 == 0 else -1
            size = rng.uniform(.17, .36)
            theta = side * rng.uniform(.34, 1.02)
            center = len(verts)
            bx = sx + side * rng.uniform(.061, .18)
            for u, v in ((0, .36), (-.22, 0), (-.65, .13), (-.74, .49), (-.32, .68),
                         (-.21, .81), (0, 1), (.22, .77), (.34, .70), (.71, .53), (.66, .12), (.22, 0)):
                dx = size * (u * math.cos(theta) - v * math.sin(theta))
                dy = size * (u * math.sin(theta) + v * math.cos(theta))
                verts.append(point(bx + dx, sy - dy, sz + .15 + size * (.38 - .42 * abs(u) - .10 * v)))
            faces.extend((center, center + j, center + j % 11 + 1) for j in range(1, 12))
        mesh("Lobed climbing ivy with folded leaf blades", verts, faces, foliage[stem % len(foliage)], True)


def lantern_scroll(x, y, wall, hook):
    metal = iron
    box("Forged mounting plate with four rivets", (x, y - .13, wall), (.19, .48, .095), metal, .025)
    curve = [(x, y, wall), (x, y + .10, wall + .31), (x, y + .14, hook - .19), (x, y + .025, hook)]
    loft("Swept wrought-iron arm", [(*p, .038, .032) for p in curve], metal, 8)
    for turn, factor in ((1, 1.0), (-1, .66)):
        rows = []
        for index in range(37):
            progress = index / 36
            angle = -math.pi / 2 + turn * progress * math.tau * 1.23
            radius = (.285 - progress * .247) * factor
            yy = y - .065 + radius * math.sin(angle)
            zz = wall + (.31 if turn == 1 else .76) + radius * math.cos(angle)
            thickness = .034 - .014 * progress
            rows.append((x, yy, zz, thickness, thickness))
        loft("Hand-forged scroll beneath the lantern arm", rows, metal, 7)


def west_house():
    width, depth = 8.16, 6.20
    face = depth / 2
    box("Footing built into the canal street", (0, -.58, 0), (width + .2, 1.30, depth + .22), market_ashlar[2], .05)
    lower_walls(width, depth, -2.85, 1.47, 3)
    for row in range(4):
        shift = .30 * (row % 2)
        for column in range(13):
            start = -width * .5 + column * .65 - shift
            left, right = max(-width * .5, start), min(width * .5, start + .65)
            if right - left < .09:
                continue
            box("Raised ashlar up to the jettied timber sill", ((left + right) / 2, 3.27 + row * .419, face + .024),
                (right - left - .014, .401, .134), market_ashlar[(column * 3 + row) % 4], .028)
    box("Continuous masonry backing below the timber floor", (0, 3.93, 0), (width, 1.72, depth), market_ashlar[1], .05)
    upper_wall(width + .32, depth + .46, 4.76, 8.02, (), lit_glass)
    for left, right in ((-3.92, -1.48), (-1.34, .88), (3.10, 4.09)):
        timber("Long diagonal brace of the front timber frame", (left, 5.03, face + .27),
               (right, 7.88, face + .27), .18, .20)
        if right - left > 1.5:
            timber("Low diagonal in the front timber bay", (left, 7.38, face + .27),
                   (right, 5.18, face + .27), .16, .16)
    for x in (-1.40, .97, 3.18):
        box("Hefty uprights between the front bays", (x, 6.45, face + .27), (.19, 3.15, .21), oak, .027)
    arch_window(2.06, 6.95, face + .37, 1.19, 1.85, lit_glass)
    flower_trough(2.07, 5.87, face + .69, 1.66, 902)
    rounded_door(-2.85, .07, face + .13, 1.35, 1.51)
    box("Dark reveal behind the lower leaded light", (1.47, 1.351, face + .126), (.82, 1.24, .132), shade, .025)
    box("Amber glass in the lower window", (1.47, 1.351, face + .213), (.68, 1.169, .044), lit_glass, .016)
    crown = [point(1.47 + .342 * math.cos(math.pi * i / 16), 1.935 + .369 * math.sin(math.pi * i / 16), face + .218)
             for i in range(17)]
    mesh("Curved amber glass above the lower sash", crown, [tuple(range(len(crown)))], lit_glass)
    for height in (1.04, 1.43, 1.82):
        grid = [(1.47, height - .195, face + .249), (1.19, height, face + .249),
                (1.47, height + .195, face + .249), (1.75, height, face + .249)]
        for a, b in zip(grid, grid[1:] + grid[:1]):
            timber("Leaded diamond running up the lower sash", a, b, .028, .022, oak)
    masonry_ring(1.47, face + .26, 1.94, .382, .42, .17, .19, 2.65)
    for side in (-1, 1):
        for course in range(3):
            box("Deep chamfered jamb beside the amber light", (1.47 + side * .465, .95 + .40 * course, face + .134),
                (.17, .382, .22), market_ashlar[(course + 1) % 4], .023)
    shed_roof(8.86, face + .11, face + 1.57, 5.37, 4.14, .073)
    lantern_scroll(1.67, 4.00, face + .17, face + 1.43)
    wall_roof(0, 8.02, -.08, 9.12, 7.39, 2.20, market_slate, slate_courses)
    climbing_ivy(-1.56, face + .271)
    cask(1.27, face + .75, 1.19)
    crate(.09, 0, face + .78, .77, .73, .65)
    craft.dormer(-2.08,8.71,2.32,1.85,1.63,craft.SEA)
    craft.finial(3.97,10.24,-.08,.59)
    export_house("atlas_moonbridge_west_eaves")


def stair_house():
    width, depth = 5.88, 4.80
    face = depth / 2
    box("Deep cottage footings", (0, -.42, 0), (width + .24, .90, depth + .28), market_ashlar[2], .061)
    lower_walls(width, depth, -1.24, 1.17, 4)
    arch_window(1.17, 1.55, face + .15, .86, 1.17)
    rounded_door(-1.24, .048, face + .18, 1.19, 1.48)
    upper_wall(width + .18, depth + .25, 3.08, 4.17, ())
    swept_slate_roof(.06, 4.17, .05, 6.72, 5.71, 2.27, .19)
    arch_window(1.27, 4.81, face + .55, .68, .85, lit_glass)
    box("Cottage chimney", (-1.84, 4.67, -.72), (.83, 3.24, .87), market_ashlar[0], .056)
    box("Moulded chimney cap", (-1.84, 6.33, -.72), (1.06, .19, 1.06), market_ashlar[1], .041)
    flower_trough(1.25, .83, face + .38, 1.54, 612)
    hanging_ivy(2.67, face + .50, 3.67, 2.82, 729)
    craft.finial(.06,6.42,2.24,.62)
    craft.roof(-1.24,2.71,2.78,1.48,1.19,.72,craft.SEA,across=True,infill=craft.DARK)
    export_house("atlas_moonbridge_stair_cottage")


def arcade_house():
    front, rear = 3.65, .62
    spring, radius, rise, lintel = 2.71, 2.16, 2.17, 5.50
    sides = ((-7.085, 3.59, 2.60), (-3.725, 3.13, front), (3.70, 3.08, front))
    box("Continuous footing behind the riverside stairs", (-1.89, -1.32, -.73),
        (14.09, 2.62, 6.42), market_ashlar[1], .07)
    for center, width, wall in sides:
        setback = front - wall
        box("Canal-facing plinth underneath the arcade wing", (center, -1.35, .23 - setback / 2),
            (width, 2.68, 7.47 - setback), market_ashlar[2], .052)
        for row in range(5):
            for col in range(round(width / .74)):
                left = center - width * .5 + col * .74
                box("Weathered limestone below the arcade landing", (left + .38, -.263 - .48 * row, wall + .32),
                    (.717, .457, .13), market_ashlar[(col + row * 2) % 4], .032)
        box("Thick stone wing of the recessed arcade", (center, lintel / 2, -setback / 2),
            (width, lintel, front + wall), market_ashlar[0], .069)
        count = math.ceil(width / .73)
        for row in range(12):
            for col in range(count + 1):
                start = (col - .5 * (row % 2)) * (width / count)
                left, right = max(0., start), min(width, start + width / count)
                if right - left < .10:
                    continue
                x = center - width / 2 + (left + right) / 2
                box("Offset limestone ashlar", (x, .230 + .452 * row, wall + .045),
                    (right - left - .018, .416, .16), market_ashlar[(col + row * 2) % 4], .034)
    box("Stone back wall in the arcade alcove", (0, lintel / 2, rear - .16),
        (4.36, lintel, .40), market_ashlar[3], .049)
    box("Full base beneath the rear part of the inn", (0, lintel / 2, -1.56),
        (4.34, lintel, 3.58), market_ashlar[0], .037)
    for row in range(6):
        for side in (-1, 1):
            for col in range(7):
                z = rear + .26 + col * .443 + .09 * (row % 2)
                box("Recessed limestone courses along the sides of the vault", (2.116 * side, .26 + row * .405, z),
                    (.12, .384, .410), market_ashlar[(row * 2 + col) % 4], .030)
    for z in (rear + .11, front + .15):
        masonry_ring(0, z, spring, radius, rise, .34, .25, lintel)
    for index in range(24):
        a, b = (index + .014) * math.pi / 24, (index + .986) * math.pi / 24
        vertices = [point(radius * math.cos(t), spring + rise * math.sin(t), z)
                    for t, z in ((a, rear), (b, rear), (b, front), (a, front))]
        mesh("Stone lining of the deep barrel vault", vertices, [(3, 2, 1, 0)], market_ashlar[index % 4])
    arch_window(1.08, 2.01, rear + .17, 1.00, 1.54, lit_glass)
    for x, z, scale in ((-1.02, 2.18, .95), (.14, 1.77, .88), (1.47, 1.39, 1.05)):
        cask(x, z, scale)
    crate(-.25, 0, 1.14, .79, .61, .72)
    rounded_door(-4.34, .09, front + .16, 1.39, 1.84)
    arch_window(-7.11, 2.51, 2.72, .96, 1.68, lit_glass)
    arch_window(3.49, 2.21, front + .11, 1.11, 1.73, lit_glass)

    on_side(lambda: upper_wall(14.23, 7.98, 5.48, 8.97, (-4.37, -1.19, 2.36, 5.41), lit_glass, False), -1.87, 0)
    for x in (-7.46, -4.65, -1.28, 2.01, 4.65):
        timber("Oak upright above the arcade", (x, 5.62, 4.04), (x, 8.73, 4.04), .19, .22)
    for x in (-8.50, -7.01, -5.69):
        timber("Cantilever brace over the quay path", (x, 4.77, 2.69), (x, 5.47, 3.86), .191, .172)
    for left, right in ((-8.87, -7.10), (-6.03, -4.39), (-3.83, -1.96), (-1.40, .17), (.51, 2.14), (3.02, 4.82)):
        sill_braces(left, right, 5.64, 4.142)
    for x, length in ((-6.24, 1.30), (-3.06, 1.74), (.49, 1.46), (3.54, 2.15)):
        flower_trough(x, 6.50, 4.57, 1.72, 711 + round(x * 17))
        hanging_ivy(x + .44, 4.72, 6.44, length, 823 + round(x * 7))

    on_side(lambda: swept_slate_roof(-.02, 8.94, .52, 9.28, 13.64, 6.86, .59), -.52, math.pi / 2)
    swept_slate_roof(-6.35, 8.68, .10, 5.67, 9.37, 5.42, .54)
    arch_window(-6.35, 10.95, 4.91, .91, 1.65, lit_glass)
    inn_chimney(1.02, 2.74, 12.38)
    on_side(inn_upstream_wall, -8.96, -math.pi / 2)
    inn_river_wing()
    craft.finial(-6.35,14.06,4.12,1.20)
    craft.finial(2.41,15.78,0,.98)
    craft.dormer(-1.92,10.63,2.86,2.06,2.32,craft.SEA)
    export_house("atlas_moonbridge_arcade_inn")

def inn_upstream_wall():
    box("Closed oak soffit beneath the overhanging gable", (-.02, 8.97, .198),
        (8.72, .17, .56), cedar, .024)
    for y, height in ((5.55, .23), (6.45, .14), (8.86, .21)):
        box("Continuous oak tie on the upstream elevation", (0, y, .029),
            (7.87, height, .205), oak, .022)
    for x in (-3.82, -2.44, -.82, .82, 2.43, 3.82):
        box("Mortised oak upright on the upstream elevation", (x, 7.22, .026),
            (.17, 3.34, .20), oak, .026)
    for left, right in ((-3.72, -2.52), (-2.33, -.91), (-.70, .70), (.91, 2.33), (2.52, 3.71)):
        sill_braces(left, right, 5.63, .105)
    for x, seed in ((-1.63, 886), (1.62, 891)):
        arch_window(x, 7.45, .049, .85, 1.46, lit_glass)
        flower_trough(x, 6.57, .29, 1.14, seed)
    for x in (-3.72, 3.72):
        direction = math.copysign(1, x)
        timber("Wind brace on the upstream gable wall", (x, 8.58, .109),
               (x - direction * 1.11, 6.44, .109), .134, .095)

    for course in range(12):
        y = .247 + .463 * course
        for col in range(8):
            start = -3.63 + (col - .5 * (course % 2)) * 1.02
            left, right = max(-3.63, start), min(3.63, start + 1.02)
            if right - left < .10:
                continue
            box("Staggered dressed stone facing the bridge", ((left + right) * .5, y, -.234),
                (right - left - .021, .432, .176), market_ashlar[(course * 3 + col) % 4], .031)
    arch_window(.34, 2.35, -.156, .78, 1.24, lit_glass)


def inn_river_wing():
    center = 7.30
    front = 4.24
    box("Stone base of the riverside wing", (center, 1.04, .29), (4.62, 8.34, 7.72), market_ashlar[0], .072)
    for course in range(17):
        y = -2.84 + course * .483
        for col in range(6):
            left = max(-2.31, -2.31 + (col - .5 * (course % 2)) * .91)
            right = min(2.31, -2.31 + (col + 1 - .5 * (course % 2)) * .91)
            if right - left < .1:
                continue
            x = center + (left + right) * .5
            box("Staggered hammered limestone on the riverside wing", (x, y, front - .037),
                (right - left - .018, .456, .20), market_ashlar[(course + col * 3) % 4], .036)
    box("Overhanging frame above the stone wing", (center, 6.95, .38), (4.89, 3.50, 8.04), lime[0], .067)
    for y in (5.28, 6.10, 8.65):
        box("Moulded sill and eaves ties of the riverside wing", (center, y, 4.42), (4.96, .18, .24), oak, .024)
    for x in (5.01, 6.20, 7.29, 8.44, 9.67):
        box("Mortised post of the riverside wing", (x, 6.95, 4.42), (.17, 3.42, .22), oak, .023)
    for x in (6.20, 8.44):
        arch_window(x, 7.23, 4.57, .97, 1.54, lit_glass)
        flower_trough(x, 6.29, 4.76, 1.22, 843 + round(x))
    sill_braces(5.16, 7.21, 5.34, 4.53)
    sill_braces(7.35, 9.57, 5.34, 4.53)
    arch_window(7.42, 2.41, front + .11, 1.09, 1.52, lit_glass)
    swept_slate_roof(center, 8.67, .45, 5.70, 8.77, 3.72, .29)
    arch_window(center, 9.94, 4.91, .79, 1.20, lit_glass)
    for x in (5.54, 8.71, 9.45):
        hanging_ivy(x, 4.74, 6.45, 1.46 + (x % 1.0), round(127 * x))


def awning_house():
    width, depth = 6.77, 5.54
    face = depth / 2
    box("Raised stone footing on the side street", (0, -.78, 0), (width + .26, 1.63, depth + .22), market_ashlar[1], .051)
    for row in range(3):
        for col in range(11):
            x = -3.22 + (col - .37 * (row % 2)) * .64
            if abs(x) < 3.15:
                box("Stone courses below the shop doorstep", (x, -.24 - row * .43, face + .123),
                    (.605, .406, .18), market_ashlar[(row + col * 3) % 4], .034)
    lower_walls(width, depth, -.71, 1.48, 5)
    upper_wall(width + .22, depth + .30, 3.05, 7.35, (), lit_glass)
    for x in (-2.55, -.87, .92, 2.58):
        box("Long oak posts between the shuttered shop bays", (x, 5.20, face + .19), (.17, 4.20, .19), oak, .024)
    for x in (-1.76, 1.76):
        arch_window(x, 6.37, face + .24, .89, 1.23, lit_glass)
    for a, b in ((-3.23, -1.12), (-1.01, .84), (1.09, 3.18)):
        sill_braces(a, b, 3.18, face + .27)
    on_side(lambda: swept_slate_roof(0, 7.32, 0, 6.69, 7.88, 2.36, .27), 0.0, math.pi / 2)
    swept_slate_roof(-2.17, 7.38, 1.79, 3.81, 3.80, 3.57, .37)
    arch_window(-2.17, 8.51, face + .96, .65, .93, lit_glass)
    rounded_door(-.71, .071, face + .13, 1.16, 1.51)
    arch_window(1.48, 1.49, face + .14, .92, 1.21, lit_glass)
    for x in (-2.73, 2.73):
        box("Canopy oak stanchion", (x, 2.465, 5.27), (.20, 4.93, .21), oak, .027)
        timber("Rafter below linen", (x, 6.21, face + .17), (x, 4.95, 5.27), .13, .14)
        timber("Short knee brace supporting the shop canopy", (x, 4.16, 5.27), (x, 4.90, 4.54), .11, .11)
    timber("Rod supporting the near edge of the linen", (-2.90, 4.94, 5.29),
           (2.90, 4.94, 5.29), .095, .095)
    vertices, faces = [], []
    columns, rows = 40, 15
    for row in range(rows + 2):
        t = min(1.0, row / rows)
        for i in range(columns + 1):
            s = i / columns
            scallop = .5 - .5 * math.cos(s * math.tau * 7)
            y = 6.31 - 1.29 * t - (.21 + .13 * scallop) * math.sin(t * math.pi * .88)
            if row > rows:
                y -= .14 + .15 * scallop
            vertices.append(point(-2.91 + 5.82 * s, y, face + .18 + 2.45 * t + .036 * scallop * t))
            if row and i:
                k = len(vertices) - 1
                faces.append((k - columns - 2, k - columns - 1, k, k - 1))
    canvas = mesh("Cream cloth under tension with a scalloped hanging edge", vertices, faces, linen, True)
    canvas.data.materials.append(linen_edge)
    for face_polygon in canvas.data.polygons[-columns:]:
        face_polygon.material_index = 1
    lantern_scroll(-1.91, 3.23, face + .19, 3.77)
    cask(-2.06, 4.04, .74)
    crate(1.49, 0, 4.29, .92, .68, .73)
    craft.dormer(1.29,7.94,2.33,2.05,1.96,craft.SEA)
    craft.finial(-2.17,10.91,3.4,.74)
    export_house("atlas_moonbridge_linen_house")


def oak_crown(sprays, rng):
    up = Vector((0, 1, 0))
    rim = ((0, 0), (.12, .27), (.23, .46), (.32, .48), (.37, .35), (.46, .63),
           (.53, .68), (.61, .55), (.64, .39), (.78, .44), (.91, .26), (1, .04),
           (.92, -.19), (.83, -.35), (.73, -.33), (.61, -.24), (.58, -.54),
           (.49, -.62), (.40, -.56), (.36, -.36), (.26, -.41), (.14, -.27))
    shadow = Vector((.048, .144, .095))
    meadow = Vector((.184, .341, .088))
    sunward = Vector((.428, .656, .170))
    vertices, faces, texcoords, colors = [], [], [], []
    for start, tip in sprays:
        direction = (tip - start).normalized()
        transverse = direction.cross(up).normalized()
        for index in range(8):
            progress = .12 + .117 * index
            spread = math.sin(math.pi * progress)
            for side in (-1, 1):
                base = start.lerp(tip, progress + side * .022)
                base += transverse * (rng.uniform(.04, .64) * side * spread) + up * rng.uniform(-.34, .31)
                outward = (direction * rng.uniform(.27, .94) + transverse * (side * rng.uniform(.25, 1.0))
                           + up * rng.uniform(-.67, .57)).normalized()
                size = rng.uniform(.32, .67) * (.69 + .36 * spread)
                width = size * rng.uniform(.57, .77)
                lateral = outward.cross(up).normalized()
                lateral = lateral * .88 + up * rng.uniform(-.38, .38)
                normal = lateral.cross(outward).normalized()
                exposure = max(0.0, min(1.0, .25 + base.z * .074 + (base.y - 7.25) * .22 + rng.uniform(-.22, .24)))
                tint = shadow.lerp(meadow, min(exposure * 1.7, 1.0)).lerp(sunward, exposure ** 2.25)
                drift = rng.uniform(-.055, .055)
                lobe = rng.uniform(.85, 1.09)
                first = len(vertices)
                for along, across in ((.46, 0), *rim):
                    bend = across * lobe + drift * math.sin(along * math.pi)
                    bowl = math.sin(along * math.pi) * (.08 - abs(bend) * .16) - .16 * along ** 3
                    p = base + outward * (size * along) + lateral * (width * bend) + normal * (size * bowl)
                    vertices.append(point(*p))
                    texcoords.append((along, .5 + across * .5))
                    shade = .86 + .16 * along + (.073 if across > 0 else 0)
                    colors.append((*(tint * shade), 1.0))
                for i in range(len(rim)):
                    faces.append((first, first + i + 1, first + (i + 1) % len(rim) + 1))
    foliage = mesh("Folded oak leaves with asymmetric lobes and fine midribs", vertices, faces, canopy, True)
    uv = foliage.data.uv_layers.new(name="Leaf veins")
    for loop in foliage.data.loops:
        uv.data[loop.index].uv = texcoords[loop.vertex_index]
    pigment = foliage.data.color_attributes.new(name="Leaf pigment", type="FLOAT_COLOR", domain="POINT")
    pigment.data.foreach_set("color", [channel for tint in colors for channel in tint])
    foliage.data.color_attributes.active_color = pigment


def terrace_oak():
    rng = random.Random(64012)
    up = Vector((0, 1, 0))
    trunk = [(0, -.19, 0, .48), (-.06, .43, .07, .40), (.12, 1.56, .22, .34),
             (.45, 2.73, .69, .29), (1.03, 4.04, 1.52, .235), (1.56, 5.18, 1.83, .175),
             (1.92, 6.36, 1.69, .094), (2.40, 7.56, 1.57, .023)]
    bark_tube("Curved oak trunk above the terrace stair", trunk, OAK_BARK, .58, 22)
    for index, angle in enumerate((.45, 2.19, 2.88, 3.59, 4.75)):
        x, z = math.cos(angle), math.sin(angle)
        bark_tube("Exposed roots sunk into the terrace bed", [(x*.17, .37, z*.17, .18),
                  (x*.48, .12, z*.51, .116), (x*.83, -.12, z*.80, .031)], OAK_BARK, index, 9)
    limbs = [((.45, 2.73, .69), (-1.18, 6.69, .27), .163), ((.72, 3.40, 1.11), (1.22, 6.77, 2.91), .142),
             ((1.03, 4.04, 1.52), (3.69, 7.30, 3.28), .167), ((1.34, 4.71, 1.73), (3.09, 6.96, -.67), .132),
             ((1.56, 5.18, 1.83), (4.04, 8.19, 2.72), .154), ((1.75, 5.80, 1.77), (.18, 8.62, -.56), .117),
             ((1.92, 6.36, 1.69), (1.72, 9.02, 2.66), .096), ((1.10, 4.22, 1.63), (.20, 6.82, 2.45), .098),
             ((2.09, 6.85, 1.62), (2.88, 9.26, 1.18), .068), ((2.61, 6.34, 2.57), (3.58, 7.44, 4.13), .061)]
    sprays = []
    for index, (root, end, radius) in enumerate(limbs):
        start, tip = Vector(root), Vector(end)
        tangent = (tip - start).normalized()
        side = tangent.cross(up).normalized()
        bend = start.lerp(tip, .52) - up * .29 + side * (.17 * (-1) ** index)
        knee = bend.lerp(tip, .64) + up * (.13 if index % 3 == 0 else -.09)
        bark_tube("Swept limbs under the oak crown", [(*start, radius), (*bend, radius*.71),
                  (*knee, radius*.35), (*tip, .024)], OAK_BARK, index + 2, 14)
        for shoot in range(5):
            anchor = bend.lerp(tip, .14 + shoot * .184)
            sign = (-1) ** shoot
            fork = anchor + tangent * rng.uniform(.28, .67) + side * (sign * rng.uniform(.31, .97))
            fork += up * rng.uniform(-.18, .44)
            crown = fork + tangent * rng.uniform(.53, .91) + side * (sign * rng.uniform(.26, .80))
            crown += up * rng.uniform(-.46, .54)
            bark_tube("Tapered oak shoots", [(*anchor, .045), (*fork, .031), (*crown, .008)],
                      OAK_BARK, index * 8 + shoot, 7)
            sprays.append((fork, crown))
            for direction in (-1, 1):
                stem = fork.lerp(crown, .46)
                plume = crown + side * (direction * rng.uniform(.25, .82)) + up * rng.uniform(-.48, .57)
                twig_tip = stem.lerp(plume, .85)
                bark_tube("Fine branching inside the leaf sprays", [(*stem, .015), (*twig_tip, .004)],
                          OAK_BARK, index * 5 + shoot, 5)
                sprays.append((stem, plume))
    oak_crown(sprays, rng)
    export("atlas_moonbridge_terrace_oak")


def terrace_vines():
    for x, length, seed in ((-.82, 2.92, 309), (.05, 2.26, 701), (.52, 3.37, 904)):
        hanging_ivy(x, 0, .14, length, seed)
    export("atlas_moonbridge_terrace_vines")


if __name__ == "__main__":
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    options = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if options == ["east_bank"]:
        arcade_house()
        awning_house()
    elif options == ["west_bank"]:
        west_house()
        stair_house()
    elif options == ["oak"]:
        terrace_oak()
    else:
        west_house()
        stair_house()
        arcade_house()
        awning_house()
        terrace_oak()
        terrace_vines()
