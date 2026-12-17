"""Blender 4.5 background script. Pass a staging directory after --."""
import math
import struct
from itertools import groupby
import sys
from array import array
from pathlib import Path

import bmesh
import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from bake_model_pigment import contact


def chamfer_template(stage):
    # At unit size the planar bevel is 0.1. The baker scales each inset by
    # the shortest dimension of the target part so its highlights stay even.
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.1, segments=1, affect="EDGES")
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    with (stage / "chamfer.bin").open("wb") as out:
        for face in bm.faces:
            for vertex in reversed(list(face.verts)):  # Source front faces are clockwise.
                out.write(struct.pack("<3f", *vertex.co))
    bm.free()


def lower_detail(points, indices, angle):
    mesh = bpy.data.meshes.new("Surface")
    mesh.from_pydata(points.tolist(), [], indices.reshape(-1, 3).tolist())
    mesh.validate()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bpy.data.meshes.remove(mesh)
    origin = bm.verts.layers.int.new("source_index")
    for v in bm.verts:
        v[origin] = v.index
    # Overlaid ribbons and intersecting leaf cards can have duplicate or
    # non-manifold faces. Keep their original drawing order and silhouette.
    if any(len(edge.link_faces) > 2 for edge in bm.edges) or any(face.calc_area() < 1e-12 for face in bm.faces):
        bm.free()
        return array("I", indices.tobytes())
    # Dissolve only within existing islands. UV seams, hard normals and color
    # splits are distinct input vertices. Every output index names an original
    # vertex, so all LODs use the same UVs, material data and vertex buffers.
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(angle), use_dissolve_boundaries=False,
                             verts=list(bm.verts), edges=list(bm.edges), delimit={"NORMAL"})
    bmesh.ops.triangulate(bm, faces=[face for face in bm.faces if len(face.verts) > 3])
    result = array("I", (v[origin] for face in bm.faces for v in face.verts))
    bm.free()
    return result


def surfaces(stream):
    while header := stream.read(16):
        mesh, ident, vertices, elements = struct.unpack("<IIII", header)
        points = np.frombuffer(stream.read(vertices*12), "<f4").reshape(-1, 3)
        indices = np.frombuffer(stream.read(elements*4), "<i4")
        normals = np.frombuffer(stream.read(vertices*12), "<f4").reshape(-1, 3)
        yield mesh, ident, points, indices, normals


def bake(stage):
    chamfer_template(stage)
    if not (stage / "surfaces.bin").exists():
        return
    count = detailed = original = distant = 0
    with (stage / "surfaces.bin").open("rb") as src, (stage / "lods.bin").open("wb") as out:
        for _, grouped in groupby(surfaces(src), key=lambda surface: surface[0]):
            group = list(grouped)
            coords = np.concatenate([part[2] for part in group])
            normals = np.concatenate([part[4] for part in group])
            offset = 0
            ranges, triangles = [], []
            for _, ident, points, indices, _ in group:
                ranges.append((offset,offset+len(points)))
                triangles.append(indices.reshape(-1,3)+offset)
                offset += len(points)
            extent = np.ptp(coords,axis=0)
            radius = max(.0001,min(max(extent)*.11,np.sort(extent)[1]*.28))
            shade = np.rint(255*contact(coords,normals,np.concatenate(triangles),ranges,radius,.58)).astype("u1")
            for (_, ident, points, indices, _), (start,end) in zip(group,ranges):
                vertices, elements = len(points),len(indices)
                assert indices.size % 3 == 0 and indices.min() >= 0 and indices.max() < vertices
                levels = []
                previous = elements
                if elements >= 180 and elements > vertices:
                    for angle, error in ((7, 0.004), (21, 0.018)):
                        lod = lower_detail(points, indices, angle)
                        if 0 < len(lod) < previous * 0.88:
                            levels.append((error * float(np.ptp(points, axis=0).max()), lod))
                            previous = len(lod)
                out.write(struct.pack("<I",ident) + shade[start:end].tobytes() + struct.pack("<I",len(levels)))
                for error, lod in levels:
                    out.write(struct.pack("<fI", error, len(lod)) + lod.tobytes())
                count += 1
                detailed += bool(levels)
                original += elements // 3
                distant += previous // 3
    print(f"{count} rigid surfaces, {detailed} with distance LOD, triangles {original} -> {distant}")


if __name__ == "__main__":
    bake(Path(sys.argv[sys.argv.index("--") + 1]))
