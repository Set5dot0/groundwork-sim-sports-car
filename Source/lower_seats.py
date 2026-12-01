"""Lower both seats in the fitted Orange Lambo GLB while retaining their floor rails."""

import argparse
from collections import Counter
import hashlib
import json
import math
from pathlib import Path
import struct


DROP = .075
POSITION = struct.Struct("<3f")
SEAT_TRIM = (
    "backrest insert", "backrest piping", "backrest piping.001",
    "cushion bolster", "cushion bolster.001", "cushion insert",
    "headrest insert", "seatback shell",
)


def unpack_glb(data):
    magic, version, length, json_size, kind = struct.unpack_from("<4sIII4s", data)
    if (magic, version, length, kind) != (b"glTF", 2, len(data), b"JSON"):
        raise ValueError("Expected a complete GLB 2.0 file")
    boundary = 20 + json_size
    size, kind = struct.unpack_from("<I4s", data, boundary)
    if kind != b"BIN\0" or size != len(data) - boundary - 8 or size % 4:
        raise ValueError("Expected one aligned BIN chunk")
    return json.loads(data[20:boundary]), data[boundary + 8:]


def pack_glb(model, binary, json_size):
    data = json.dumps(model, ensure_ascii=True, separators=(",", ":")).encode()
    if len(data) > json_size:
        raise ValueError("Seat position bounds exceed the original JSON chunk size")
    data += b" " * (json_size - len(data))
    return (
        struct.pack("<4sIII4s", b"glTF", 2, 28 + len(data) + len(binary), len(data), b"JSON")
        + data + struct.pack("<I4s", len(binary), b"BIN\0") + binary
    )


def close(a, b):
    return math.isclose(a, b, rel_tol=0, abs_tol=2e-6)


def update_seats(model, original):
    nodes = model["nodes"]
    cabin, = [i for i, node in enumerate(nodes) if node.get("name") == "Cabin"]
    parents = {child: i for i, node in enumerate(nodes) for child in node.get("children", [])}
    transform = {"matrix", "translation", "rotation", "scale"}
    parent = cabin
    while parent is not None:
        if transform & nodes[parent].keys():
            raise ValueError(f"Unexpected local transform on {nodes[parent]['name']}")
        parent = parents.get(parent)
    cabin_nodes = {nodes[i]["name"]: nodes[i] for i in nodes[cabin]["children"]}
    mesh_uses = Counter(node["mesh"] for node in nodes if "mesh" in node)
    accessor_uses = Counter()
    for mesh in model["meshes"]:
        for piece in mesh["primitives"]:
            accessor_uses.update(piece["attributes"].values())
            if "indices" in piece:
                accessor_uses[piece["indices"]] += 1
    views = model["bufferViews"]
    accessors = model["accessors"]
    view_uses = Counter(accessor.get("bufferView") for accessor in accessors)
    binary = bytearray(original)
    edited = []

    def attributes_for(name):
        node = cabin_nodes[name]
        mesh = node["mesh"]
        primitive, = model["meshes"][mesh]["primitives"]
        if (node.keys() & (transform | {"children", "skin"}) or mesh_uses[mesh] != 1
                or "targets" in primitive or "TANGENT" in primitive["attributes"]):
            raise ValueError(f"Unexpected cabin seat mesh at {name}")
        return primitive["attributes"]

    def geometry(index):
        accessor = accessors[index]
        view_index = accessor["bufferView"]
        view = views[view_index]
        start = view.get("byteOffset", 0)
        end = start + POSITION.size * accessor["count"]
        if ((accessor["type"], accessor["componentType"]) != ("VEC3", 5126)
                or accessor.get("byteOffset", 0) or "sparse" in accessor
                or view["buffer"] != 0 or view.get("byteStride", 12) != 12
                or end != start + view["byteLength"] or end > len(binary)
                or accessor_uses[index] != 1 or view_uses[view_index] != 1):
            raise ValueError(f"Expected an independent packed seat accessor at {index}")
        vertices = list(POSITION.iter_unpack(binary[start:end]))
        return accessor, start, end, vertices

    def write(start, end, vertices):
        binary[start:end] = b"".join(POSITION.pack(*vertex) for vertex in vertices)
        edited.append((start, end))

    floor = geometry(attributes_for("Cabin floor")["POSITION"])[0]["max"][1]
    if not close(floor, .548):
        raise ValueError("Unexpected cabin floor height")
    for side, base_name in (("Driver", "OrangeLamboSeat"), ("Passenger", "Passenger seat base")):
        base = geometry(attributes_for(base_name)["POSITION"])[0]
        if not close(base["min"][1], .675):
            raise ValueError(f"Unexpected original {side.lower()} seat base height")
        for name in (base_name, *(f"{side} {field}" for field in SEAT_TRIM),
                     f"{side} seat support", f"{side} seat support.001"):
            fields = attributes_for(name)
            accessor, start, end, vertices = geometry(fields["POSITION"])
            support = "seat support" in name
            if support:
                bottom, top = accessor["min"][1], accessor["max"][1]
                if not close(bottom, .551) or not close(top, .683):
                    raise ValueError(f"Unexpected original support height on {name}")
                scale = (top - bottom - DROP) / (top - bottom)
                lowered = [(x, bottom + (y - bottom) * scale, z) for x, y, z in vertices]
                _, normal_start, normal_end, normals = geometry(fields["NORMAL"])
                normal_vectors = [(x, y / scale, z) for x, y, z in normals]
                write(normal_start, normal_end, [tuple(v / math.hypot(*n) for v in n) for n in normal_vectors])
            else:
                lowered = [(x, y - DROP, z) for x, y, z in vertices]
            write(start, end, lowered)
            quantized_y = [y for _, y, _ in POSITION.iter_unpack(binary[start:end])]
            accessor["min"][1], accessor["max"][1] = min(quantized_y), max(quantized_y)

    last = 0
    for start, end in sorted(edited):
        if start < last or binary[last:start] != original[last:start]:
            raise ValueError("Seat edits changed or overlapped an unrelated data range")
        last = end
    if binary[last:] != original[last:]:
        raise ValueError("Seat edits changed trailing data")
    return binary


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    if args.source.resolve() == args.output.resolve():
        parser.error("output must be a separate GLB")
    original = args.source.read_bytes()
    model, binary = unpack_glb(original)
    json_size, = struct.unpack_from("<I", original, 12)
    asset = pack_glb(model, update_seats(model, binary), json_size)
    args.output.write_bytes(asset)
    print(hashlib.sha256(asset).hexdigest(), args.output)


if __name__ == "__main__":
    main()
