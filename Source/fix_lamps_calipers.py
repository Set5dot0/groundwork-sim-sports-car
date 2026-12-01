"""Update the campaign coupe's lamp materials and caliper attachments."""

import argparse
import json
import struct
from pathlib import Path


def update_model(data):
    if struct.unpack_from("<4sII", data) != (b"glTF", 2, len(data)):
        raise ValueError("Expected a complete glTF 2 binary model")
    size, kind = struct.unpack_from("<I4s", data, 12)
    if kind != b"JSON":
        raise ValueError("The first model chunk must contain glTF JSON")
    model = json.loads(data[20:20 + size])
    nodes = model["nodes"]
    body, = (node for node in nodes if node.get("name") == "Body_AmericanPickup")
    wheels = {"WheelLeftFront", "WheelRightFront", "WheelLeftRear", "WheelRightRear"}
    for wheel in (node for node in nodes if node.get("name") in wheels):
        caliper, = (index for index in wheel["children"] if "Brake Caliper" in nodes[index].get("name", ""))
        # In this authored model the wheel pivots and the chassis nodes have
        # identity rotations and scales. Retain the exact neutral position.
        assert all(key not in wheel and key not in nodes[caliper] and key not in body
                   for key in ("rotation", "matrix", "scale"))
        assert "translation" not in body
        nodes[caliper]["translation"] = [
            a + b for a, b in zip(wheel["translation"], nodes[caliper].get("translation", [0, 0, 0]), strict=True)
        ]
        wheel["children"].remove(caliper)
        if not wheel["children"]:
            del wheel["children"]
        body["children"].append(caliper)
        wheels.remove(wheel["name"])
    if wheels:
        raise ValueError(f"Missing authored wheels: {', '.join(sorted(wheels))}")

    lamp_materials = {"emission_1", "light_glow_back"}
    for material in model["materials"]:
        name = material.get("name")
        if name in lamp_materials:
            material["emissiveFactor"] = [0, 0, 0]
            lamp_materials.remove(name)
    if lamp_materials:
        raise ValueError(f"Missing authored lamp materials: {', '.join(sorted(lamp_materials))}")

    updated = json.dumps(model, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    updated += b" " * (-len(updated) % 4)
    binary = data[20 + size:]
    return struct.pack("<4sIII4s", b"glTF", 2, 20 + len(updated) + len(binary), len(updated), b"JSON") + updated + binary


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("original", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    args.output.write_bytes(update_model(args.original.read_bytes()))
