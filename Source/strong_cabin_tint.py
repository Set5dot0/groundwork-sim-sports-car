"""Darken the Orange Lambo cabin pane material and baked vertex tint."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import re
import struct


# name: previous factor text, revised factor text, previous vertex RGBA,
# revised vertex alpha and neutral linear RGB, expected vertex count.
CABIN_PANES = {
    "orange_lambo_side_glass": (
        b"0.6", b"0.8", (786, 852, 983, 36700), 0.64, (0.009, 0.010, 0.012), 3085,
    ),
    "orange_lambo_windshield_glass": (
        b"0.53", b"0.71", (1245, 1376, 1573, 31457), 0.56, (0.015, 0.017, 0.019), 684,
    ),
    "orange_lambo_partition_glass": (
        b"0.54", b"0.69", (917, 1049, 1245, 32112), 0.57, (0.012, 0.014, 0.017), 367,
    ),
}


# The native vehicle material pass recognizes both glTF material names and
# mesh ancestry names such as "glazing" and the "_glass" suffix. Use neutral
# names for these scoped cabin panes so standard GLB alpha survives that pass.
PANE_NAMES = {
    "orange_lambo_side_glass": "orange_lambo_side_sheet",
    "orange_lambo_windshield_glass": "orange_lambo_cabin_front_pane",
    "orange_lambo_partition_glass": "orange_lambo_partition_sheet",
    "Door glazing | Glass": "Door pane | Charcoal",
    "Front quarter glazing | Glass": "Front quarter | Charcoal pane",
    "Rear quarter glazing | Glass": "Rear quarter | Charcoal pane",
    "Rear cabin partition | Glass": "Rear partition | Smoke panel",
    "Windshield | Glass": "Front pane | Smoke",
}


def color_offset(document, index):
    accessor = document["accessors"][index]
    view = document["bufferViews"][accessor["bufferView"]]
    if (accessor["componentType"], accessor["type"], accessor["normalized"], view["buffer"]) != (5123, "VEC4", True, 0):
        raise ValueError("Expected baked normalized RGBA16 cabin colors")
    stride = view.get("byteStride", 8)
    first = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
    count = accessor["count"]
    if count < 1 or first + stride * (count - 1) + 8 > view.get("byteOffset", 0) + view["byteLength"]:
        raise ValueError("Cabin vertex color range exceeds buffer")
    return first, stride, count


def tint(source):
    magic, version, length, json_size, json_type = struct.unpack_from("<4sIII4s", source)
    if (magic, version, length, json_type) != (b"glTF", 2, len(source), b"JSON"):
        raise ValueError("Expected a complete GLB 2.0 model")
    end = 20 + json_size
    json_chunk = source[20:end]
    before = json.loads(json_chunk)
    binary_length, binary_type = struct.unpack_from("<I4s", source, end)
    if (binary_length, binary_type) != (len(source) - end - 8, b"BIN\0"):
        raise ValueError("Expected a single BIN chunk")
    binary_start = end + 8
    result = bytearray(source)
    edits = set()
    primitives = [p for mesh in before["meshes"] for p in mesh["primitives"]]
    before_materials = before["materials"]
    expected = json.loads(json_chunk)
    for name, (old_factor, new_factor, old_color, new_alpha, new_rgb, total) in CABIN_PANES.items():
        material_index, = (i for i, material in enumerate(before_materials) if material["name"] == name)
        material = before_materials[material_index]
        if material["alphaMode"] != "BLEND" or not material["doubleSided"]:
            raise ValueError(f"{name} no longer uses the original transparent glass material")
        factor = material["pbrMetallicRoughness"]["baseColorFactor"]
        if factor != [1, 1, 1, float(old_factor)]:
            raise ValueError(f"{name} has a different base color")
        # Make exact-width token edits to preserve the preceding asset payload.
        match, = re.finditer(
            rb'"name":"' + re.escape(name.encode()) +
            rb'","pbrMetallicRoughness":\{"baseColorFactor":\[1,1,1,(' +
            re.escape(old_factor) + rb')\]', json_chunk
        )
        start, finish = (i + 20 for i in match.span(1))
        if finish - start != len(new_factor):
            raise ValueError("Revised factor must occupy the same number of bytes")
        result[start:finish] = new_factor
        edits.update(range(start, finish))
        expected["materials"][material_index]["pbrMetallicRoughness"]["baseColorFactor"][3] = float(new_factor)

        accessors = {
            primitive["attributes"]["COLOR_0"]
            for primitive in primitives if primitive.get("material") == material_index
        }
        if any(
            primitive.get("material") != material_index for primitive in primitives
            if primitive["attributes"].get("COLOR_0") in accessors
        ):
            raise ValueError(f"{name} shares its colors with another material")
        rgba = tuple(round(value * 65535) for value in (*new_rgb, new_alpha))
        vertices = 0
        for index in sorted(accessors):
            first, stride, count = color_offset(before, index)
            for offset in range(binary_start + first, binary_start + first + stride * count, stride):
                if struct.unpack_from("<4H", source, offset) != old_color:
                    raise ValueError(f"{name} has an unexpected vertex color")
                struct.pack_into("<4H", result, offset, *rgba)
                edits.update(range(offset, offset + 8))
            vertices += count
        if vertices != total:
            raise ValueError(f"{name} no longer has {total} vertices")
        print(f"{name}: {1 - float(new_factor) * new_alpha:.1%} one-layer transmission")

    for original, replacement in PANE_NAMES.items():
        names = ((original, replacement),)
        if original not in CABIN_PANES:
            names += ((original + " mesh", replacement + " mesh"),)
        for old, new in names:
            old_token = json.dumps(old).encode()
            new_token = json.dumps(new).encode()
            if len(old_token) != len(new_token) or json_chunk.count(old_token) != 1:
                raise ValueError(f"Expected one same-length name replacement for {old}")
            start = json_chunk.index(old_token) + 20
            result[start:start + len(old_token)] = new_token
            edits.update(range(start, start + len(old_token)))
            record, = (
                record for group in ("nodes", "meshes", "materials") for record in expected[group]
                if record.get("name") == old
            )
            record["name"] = new

    assert json.loads(result[20:end]) == expected
    assert len(result) == len(source)
    assert {i for i, (a, b) in enumerate(zip(source, result, strict=True)) if a != b} <= edits
    return bytes(result)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    updated = tint(args.input.read_bytes())
    args.output.write_bytes(updated)
    print(f"{sha256(updated).hexdigest()}  {args.output}")


if __name__ == "__main__":
    main()
