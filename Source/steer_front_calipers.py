"""Give the coupe's front calipers separately addressable wheel-pivot meshes."""

import argparse
import json
from pathlib import Path
import struct


FRONT_CALIPERS = (
    ("WheelRightFront", "Front Left Graphite Brake Caliper", "OrangeCoupeCaliperRightFront"),
    ("WheelLeftFront", "Front Right Graphite Brake Caliper", "OrangeCoupeCaliperLeftFront"),
)
LINEAR_TRANSFORMS = ("rotation", "matrix", "scale")


def node_index(nodes, name):
    matches = [index for index, node in enumerate(nodes) if node.get("name") == name]
    if len(matches) != 1:
        raise ValueError(f"Expected one node named {name}, found {len(matches)}")
    return matches[0]


def update_model(data, attachments=FRONT_CALIPERS):
    if struct.unpack_from("<4sII", data) != (b"glTF", 2, len(data)):
        raise ValueError("Expected a complete glTF 2 binary model")
    size, chunk_type = struct.unpack_from("<I4s", data, 12)
    if chunk_type != b"JSON":
        raise ValueError("The first model chunk must contain glTF JSON")
    binary_offset = 20 + size
    if struct.unpack_from("<I4s", data, binary_offset) != (len(data) - binary_offset - 8, b"BIN\0"):
        raise ValueError("Expected exactly one GLB binary chunk")

    model = json.loads(data[20:binary_offset])
    nodes = model["nodes"]
    root_index, = model["scenes"][model["scene"]]["nodes"]
    root = nodes[root_index]
    chassis_tree = node_index(nodes, "OldPickupBody")
    body_index = node_index(nodes, "Body_AmericanPickup")
    body = nodes[body_index]
    if chassis_tree not in root["children"] or body_index not in nodes[chassis_tree]["children"]:
        raise ValueError("Unexpected coupe body hierarchy")
    for parent in (root, nodes[chassis_tree], body):
        if any(key in parent for key in (*LINEAR_TRANSFORMS, "translation")):
            raise ValueError(f"Unexpected transform on {parent['name']}")

    for wheel_name, authored_name, native_name in attachments:
        wheel_index = node_index(nodes, wheel_name)
        caliper_index = node_index(nodes, authored_name)
        wheel, caliper = nodes[wheel_index], nodes[caliper_index]
        if wheel_index not in root["children"] or caliper_index not in body["children"]:
            raise ValueError(f"Unexpected parent for {wheel_name} or {authored_name}")
        if any(key in node for node in (wheel, caliper) for key in LINEAR_TRANSFORMS):
            raise ValueError(f"Unexpected transform for {wheel_name} or {authored_name}")
        if wheel["translation"] != caliper["translation"]:
            raise ValueError(f"{authored_name} does not share the local pivot of {wheel_name}")

        # The vertices are already wheel-local. Keeping the authored neutral
        # translation also keeps the caliper in place in a normal GLB viewer.
        body["children"].remove(caliper_index)
        root["children"].append(caliper_index)
        caliper["name"] = native_name
        model["meshes"][caliper["mesh"]]["name"] = native_name

    if not body["children"]:
        del body["children"]

    updated = json.dumps(model, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    updated += b" " * (-len(updated) % 4)
    binary = data[binary_offset:]
    header = struct.pack("<4sIII4s", b"glTF", 2, 20 + len(updated) + len(binary), len(updated), b"JSON")
    return header + updated + binary


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("original", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    args.output.write_bytes(update_model(args.original.read_bytes()))
