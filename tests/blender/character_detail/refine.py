"""Refine the two imported character rigs and fitted wardrobe in Blender's bind space.

Select a conforming set of edges across material and UV seams. Project their
midpoints onto the cubic patch implied by the artist's endpoint normals.
Existing vertices remain an exact, independently usable lower detail level.
"""
from pathlib import Path
import json
import sys

import bpy
import numpy as np


def unit(rows):
    return rows / np.maximum(np.linalg.norm(rows, axis=1, keepdims=True), 1e-12)


def edge_selection(parts, limit, growth):
    points = np.concatenate([p[0] for p in parts]).astype(np.float64)
    normals = np.concatenate([p[1] for p in parts])
    _, inverse = np.unique(np.rint(points*1e6).astype(np.int64), axis=0, return_inverse=True)
    inverse = inverse.reshape(-1)
    count = inverse.max()+1
    positions = np.zeros((count, 3))
    np.add.at(positions, inverse, points)
    positions /= np.bincount(inverse)[:, None]
    directions = np.zeros_like(positions)
    np.add.at(directions, inverse, normals)
    directions = unit(directions)
    # At a hard crease the two faces do not define one smooth tangent plane.
    agreement = np.ones(count)
    np.minimum.at(agreement, inverse, (directions[inverse]*normals).sum(axis=1))
    offset = 0
    edge_keys = []
    maps = []
    for attrs in parts:
        faces = attrs[12].reshape(-1,3)
        ids = inverse[offset:offset+len(attrs[0])]
        maps.append(ids)
        offset += len(ids)
        a, b = ids[faces], ids[faces[:,[1,2,0]]]
        edge_keys.append((np.minimum(a,b)*count+np.maximum(a,b)).ravel())
    keys, uses = np.unique(np.concatenate(edge_keys), return_counts=True)
    a, b = keys//count, keys%count
    edge = positions[b]-positions[a]
    length = np.linalg.norm(edge,axis=1)
    n0, n1 = directions[a], directions[b]
    lift = ((edge*n1).sum(axis=1)[:,None]*n1 - (edge*n0).sum(axis=1)[:,None]*n0) / 8
    lift_length = np.linalg.norm(lift,axis=1)
    lift *= np.minimum(1, np.minimum(limit,.09*length)/np.maximum(lift_length,1e-12))[:,None]
    lift[(agreement[a]<.94) | (agreement[b]<.94) | (uses>2)] = 0
    priority = length + 3*np.linalg.norm(lift,axis=1)
    order = np.argsort(-priority,kind='stable')
    order = order[length[order]>1e-7]
    budget = round(growth * sum(len(attrs[12]) for attrs in parts))
    # Splitting an edge adds exactly one triangle in every incident face.
    end = np.searchsorted(np.cumsum(uses[order]),budget)+1
    selected = np.zeros(len(keys), dtype=bool)
    selected[order[:end]] = True
    return keys, selected, lift, maps, count


def split_faces(points, faces, ids, keys, selected, lift, point_count):
    """Keep attribute seams separate while sharing the same geometric edge decision."""
    pairs = np.sort(np.stack((faces, faces[:,[1,2,0]]),axis=2),axis=2)
    local, links = np.unique(pairs.reshape(-1,2),axis=0,return_inverse=True)
    keypair = np.sort(ids[local],axis=1)
    global_edges = np.searchsorted(keys,keypair[:,0]*point_count+keypair[:,1])
    keep = selected[global_edges]
    new_ids = np.full(len(local),-1)
    new_ids[keep] = np.arange(keep.sum())+len(points)
    pairs = local[keep]
    shifts = lift[global_edges[keep]]
    positions = np.concatenate((points,points[pairs].mean(axis=1)+shifts))
    result = []
    for (a,b,c),(ab,bc,ca) in zip(faces,new_ids[links.reshape(-1,3)]):
        number = int(ab>=0)+int(bc>=0)+int(ca>=0)
        if number==0:
            result.append((a,b,c))
        elif number==3:
            result.extend(((a,ab,ca),(ab,b,bc),(ca,bc,c),(ab,bc,ca)))
        elif number==1:
            if bc>=0: a,b,c,ab=b,c,a,bc
            elif ca>=0: a,b,c,ab=c,a,b,ca
            result.extend(((a,ab,c),(ab,b,c)))
        else:
            if ab<0: a,b,c,ab,ca=c,a,b,ca,bc
            elif ca<0: a,b,c,ab,ca=b,c,a,bc,ab
            result.append((a,ab,ca))
            if np.linalg.norm(positions[ab]-positions[c]) < np.linalg.norm(positions[b]-positions[ca]):
                result.extend(((ab,b,c),(ab,c,ca)))
            else:
                result.extend(((ab,b,ca),(b,c,ca)))
    return pairs,shifts,np.asarray(result,dtype='<i4')


def skin_midpoints(bones, weights, pairs):
    width = weights.shape[1]
    ids = bones[pairs].reshape(-1,width*2)
    influences = weights[pairs].reshape(-1,width*2)
    equal = ids[:,:,None] == ids[:,None,:]
    sums = (equal*influences[:,None,:]).sum(axis=2)
    sums[np.tril(equal,-1).any(axis=2)] = 0
    order = np.argsort(-sums,axis=1,kind='stable')[:,:width]
    joints = np.take_along_axis(ids,order,axis=1)
    weights = np.take_along_axis(sums,order,axis=1)
    assert np.all(weights.sum(axis=1)>0)
    weights /= weights.sum(axis=1,keepdims=True)
    return np.where(weights>0,joints,0),weights


def interpolate(attrs, pairs, shifts, indices, category, relative_pose=False):
    out = {}
    if 10 in attrs: joints,weights = skin_midpoints(attrs[10],attrs[11],pairs)
    for slot,original in attrs.items():
        if slot==12:
            out[slot]=indices
            continue
        middle = original[pairs].mean(axis=1)
        if slot==0 and not relative_pose: middle += shifts
        elif slot==1 and not relative_pose: middle = unit(middle)
        elif slot==2 and not relative_pose:
            middle[:,:3]=unit(middle[:,:3])
            middle[:,3]=original[pairs[:,0],3]
        elif slot==4 and category=="fitted": middle += shifts[:,:2]
        elif slot==5 and category=="fitted": middle[:,0] += shifts[:,2]
        elif slot==5 and category=="robe": middle += shifts[:,:2]
        elif slot==10: middle=joints
        elif slot==11: middle=weights
        out[slot] = np.concatenate((original,middle.astype(original.dtype)))
    return out


def refine_surfaces(parts, poses, record, limit, growth):
    keys, selected, lift, maps, count = edge_selection(parts, limit, growth)
    for index, (attrs, ids) in enumerate(zip(parts, maps)):
        pairs, shifts, triangles = split_faces(attrs[0], attrs[12], ids, keys, selected, lift, count)
        parts[index] = interpolate(attrs, pairs, shifts, triangles, record["category"])
        poses[index] = [interpolate(pose, pairs, shifts, triangles, "pose", record["relative"])
                        for pose in poses[index]]


def main(folder):
    records=json.loads((folder/'source.json').read_text(encoding='utf8'))
    data=(folder/'source.bin').read_bytes()
    def read(fields):
        vertex_count=fields[0][2]//12
        arrays={}
        for slot,field in enumerate(fields):
            if field is None: continue
            _,offset,size=field
            buf=np.frombuffer(data, '<i4' if slot in (10,12) else '<f4',size//4,offset)
            arrays[slot]=buf.reshape(-1,3) if slot==12 else buf.reshape(vertex_count,-1)
        return arrays
    totals={}
    with (folder/'refined.bin').open('wb') as dst:
        def write(fields, arrays):
            for slot,values in arrays.items():
                fields[slot][1:] = [dst.tell(),values.nbytes]
                dst.write(values.tobytes())
        for key,record in records.items():
            surfaces=record["surfaces"]
            parts=[read(surface["base"]) for surface in surfaces]
            poses = [[read(pose) for pose in surface["poses"]] for surface in surfaces]
            face = key.endswith("/Face")
            limit = .00065 if face else .0025
            if record["source_version"] == 0:
                refine_surfaces(parts, poses, record, limit, 1.0)
                # Store the previous release's geometry as an index-only middle LOD.
                for surface, attrs in zip(surfaces, parts):
                    indices = attrs[12]
                    surface["middle_indices"] = [dst.tell(), indices.nbytes]
                    dst.write(indices.tobytes())
            middle_count = sum(len(attrs[12]) for attrs in parts)
            growth = 1.0 if face else .5
            refine_surfaces(parts, poses, record, limit * .5, growth)
            new_count = sum(len(attrs[12]) for attrs in parts)
            assert abs(new_count - middle_count * (1 + growth)) <= max(4, middle_count * .01), key
            for surface, attrs, targets in zip(surfaces, parts, poses):
                write(surface["base"], attrs)
                for fields, target in zip(surface["poses"], targets):
                    write(fields, target)
            totals[key] = [middle_count, new_count]
    (folder/'refined.json').write_text(json.dumps(records,separators=(',',':')),encoding='utf8')
    (folder/'counts.json').write_text(json.dumps(totals,indent=2),encoding='utf8')
    print("Blender",bpy.app.version_string,"refined",len(totals),"skinned meshes")


if __name__=="__main__":
    main(Path(sys.argv[sys.argv.index("--")+1]))
