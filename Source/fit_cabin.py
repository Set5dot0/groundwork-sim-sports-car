"""Fill the Orange Lambo's cowl and door cavities beneath the clear glass.

Usage: python fit_cabin.py previous.glb revised.glb
Coordinates are in the existing car's metres (+Z forward, +Y up).
"""
import argparse
import hashlib
import json
import math
from pathlib import Path
import struct


BASELINE = "5ad205b2c132caec8ee3d9216b21e3a651402534f0b38a773b29ae68dd524191"


def unpack_glb(data):
    magic, version, length, json_size, json_type = struct.unpack_from("<4sIII4s", data)
    if (magic, version, length, json_type) != (b"glTF", 2, len(data), b"JSON"):
        raise ValueError("Expected a complete GLB 2.0 model")
    handle = 20 + json_size
    bin_size, bin_type = struct.unpack_from("<I4s", data, handle)
    if (bin_type, bin_size) != (b"BIN\0", len(data) - handle - 8):
        raise ValueError("Expected a single BIN chunk")
    return json.loads(data[20:handle]), bytearray(data[handle + 8:])


def pack_glb(model, binary):
    body = json.dumps(model, ensure_ascii=True, separators=(",", ":")).encode()
    body += b" " * (-len(body) % 4)
    binary += b"\0" * (-len(binary) % 4)
    return (
        struct.pack("<4sIII4s", b"glTF", 2, 28 + len(body) + len(binary), len(body), b"JSON")
        + body + struct.pack("<I4s", len(binary), b"BIN\0") + binary
    )


def lerp(start, finish, t):
    return start + (finish - start) * t


def blend(a, b, t):
    return tuple(lerp(x, y, t) for x, y in zip(a, b, strict=True))


def curve(knots, x):
    for left, right in zip(knots, knots[1:]):
        if x <= right[0]:
            t = (x - left[0]) / (right[0] - left[0])
            return blend(left[1:], right[1:], t)
    return knots[-1][1:]


def triangulate_grid(rows, columns, reverse):
    triangles = []
    for row in range(rows - 1):
        for column in range(columns - 1):
            a = row * columns + column
            b = a + 1
            c = a + columns
            d = c + 1
            tris = ((a, c, b), (b, c, d))
            if reverse:
                tris = tuple(tuple(reversed(triangle)) for triangle in tris)
            triangles.extend(tris)
    return triangles


def normals_for(points, triangles):
    normals = [[0.0, 0.0, 0.0] for _ in points]
    for triangle in triangles:
        a, b, c = [points[i] for i in triangle]
        ux, uy, uz = [y - x for x, y in zip(a, b, strict=True)]
        vx, vy, vz = [y - x for x, y in zip(a, c, strict=True)]
        cross = (uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx)
        if math.hypot(*cross) < 1e-10:
            raise ValueError(f"Degenerate trim face {triangle}")
        for i in triangle:
            normals[i] = [x + y for x, y in zip(normals[i], cross, strict=True)]
    return [tuple(v / math.hypot(*n) for v in n) for n in normals]


class CabinMeshBuilder:
    def __init__(self, model, binary):
        self.model = model
        self.binary = binary
        self.cabin, = [node for node in model["nodes"] if node["name"] == "Cabin"]

    def accessor(self, values, fmt, kind, component, target, normalized=False, bounds=False):
        self.binary += b"\0" * (-len(self.binary) % 4)
        offset = len(self.binary)
        self.binary += b"".join(struct.pack(fmt, *value) for value in values)
        view = len(self.model["bufferViews"])
        self.model["bufferViews"].append({
            "buffer": 0, "byteOffset": offset, "byteLength": len(self.binary) - offset,
            "target": target,
        })
        accessors = self.model["accessors"]
        accessor = {"bufferView": view, "componentType": component, "count": len(values), "type": kind}
        if normalized:
            accessor["normalized"] = True
        if bounds:
            floats = [struct.unpack(fmt, struct.pack(fmt, *value)) for value in values]
            columns = list(zip(*floats))
            accessor["min"] = [min(column) for column in columns]
            accessor["max"] = [max(column) for column in columns]
        accessors.append(accessor)
        return len(accessors) - 1

    def add(self, name, points, triangles, colors, material_name):
        normals = normals_for(points, triangles)
        material, = [i for i, m in enumerate(self.model["materials"]) if m["name"] == material_name]
        colors = [tuple(round(c * 65535) for c in color) + (65535,) for color in colors]
        attributes = {
            "POSITION": self.accessor(points, "<3f", "VEC3", 5126, 34962, bounds=True),
            "NORMAL": self.accessor(normals, "<3f", "VEC3", 5126, 34962),
            "COLOR_0": self.accessor(colors, "<4H", "VEC4", 5123, 34962, normalized=True),
        }
        indices = self.accessor([(i,) for triangle in triangles for i in triangle], "<H", "SCALAR", 5123, 34963)
        mesh = len(self.model["meshes"])
        self.model["meshes"].append({
            "name": name, "primitives": [{"attributes": attributes, "indices": indices, "material": material}],
        })
        self.cabin["children"].append(len(self.model["nodes"]))
        self.model["nodes"].append({"name": name, "mesh": mesh})

    def grid(self, name, surfaces, material_name, reverse=False):
        rows = len(surfaces)
        columns = len(surfaces[0])
        triangles = triangulate_grid(rows, columns, reverse)
        points, colors = zip(*(val for row in surfaces for val in row))
        self.add(name, points, triangles, colors, material_name)


# Forward edge follows the windshield's curved skirt, with the outer
# corners tucked back under the A-pillars. Heights were measured in the GLB.
COWL_EDGE = (
    (0.00, 1.550, 0.771), (0.12, 1.546, 0.771), (0.23, 1.533, 0.771),
    (0.34, 1.510, 0.771), (0.44, 1.474, 0.772), (0.54, 1.425, 0.774),
    (0.63, 1.362, 0.776), (0.70, 1.307, 0.780), (0.75, 1.250, 0.782),
)
COWL_DARK = (0.018, 0.020, 0.021)
COWL_LIGHT = (0.027, 0.030, 0.032)


def deck_point(column, t):
    width = lerp(0.645, 0.750, min(t * 1.85, 1.0))
    x = column * width
    front_z, front_y = curve(COWL_EDGE, abs(x))
    back_y = 0.818 - 0.035 * abs(column) ** 6
    y = lerp(back_y, front_y, t) + 0.009 * math.sin(t * math.pi) * (1 - column ** 2)
    z = lerp(0.784, front_z, t)
    return (x, y, z)


def fit_dashboard(trim):
    xs = tuple(i / 15 for i in range(-15, 16))
    ts = (0.00, 0.065, 0.16, 0.26, 0.38, 0.50, 0.62, 0.74, 0.85, 0.93, 1.00)
    top = [
        [
            (deck_point(x, t), blend(COWL_LIGHT, COWL_DARK, 0.38 * t + 0.30 * x * x))
            for x in xs
        ]
        for t in ts
    ]
    trim.grid("Padded dashboard and demister deck", top, "Cockpit | Soft-touch dash")

    # Lower close-out panels stop the uncovered wheel housings being seen
    # from the side. They also join the apron to the new inner door skins.
    for side, name in ((1, "Driver"), (-1, "Passenger")):
        edge = [deck_point(side, t) for t in ts]
        skirt = [
            [
                ((x - side * 0.009, y, z), COWL_DARK)
                for x, y, z in edge
            ],
            [
                ((side * 0.700, min(y - 0.110, 0.673), z), (0.014, 0.016, 0.017))
                for _, y, z in edge
            ],
        ]
        trim.grid(f"{name} dash kick close-out", skirt, "Cockpit | Soft-touch dash", reverse=side < 0)

    # Shallow low-reflection outlets on the upper deck for the defroster.
    for side, name in ((1, "Driver"), (-1, "Passenger")):
        columns = tuple(side * v for v in (0.19, 0.23, 0.43, 0.47))
        outline = ((0.706, 0.728, 0.736, 0.730), (0.764, 0.780, 0.789, 0.783))
        points = []
        for row in outline:
            verts = []
            for col, t in zip(columns, row, strict=True):
                x, y, z = deck_point(col, t)
                verts.append(((x, y + 0.003, z), (0.006, 0.007, 0.008)))
            points.append(verts)
        trim.grid(f"{name} demister outlet", points, "Cockpit | Display black", reverse=side < 0)
        for index, blend_t in enumerate((0.30, 0.62)):
            grille_thickness = 0.052
            slat = []
            for offset in (-grille_thickness, grille_thickness):
                row = []
                for col, start, finish in zip(columns, *outline, strict=True):
                    t = lerp(start, finish, blend_t + offset)
                    x, y, z = deck_point(col, t)
                    row.append(((x, y + 0.0044, z), (0.026, 0.030, 0.032)))
                slat.append(row)
            trim.grid(f"{name} demister louver {index + 1}", slat, "Cockpit | Soft-touch dash", reverse=side < 0)


# Side-profile stations track the seam underneath the left and right
# window mouldings. Close-outs finish behind the seat backs and below
# the glass; the door bolsters, pulls and handles stay over the trim.
BELT_LINE = (
    (-0.605, 0.620, 0.878), (-0.538, 0.655, 0.876), (-0.435, 0.676, 0.871),
    (-0.275, 0.699, 0.860), (-0.184, 0.711, 0.852), (-0.111, 0.722, 0.846),
    (0.041, 0.738, 0.832), (0.133, 0.748, 0.824), (0.224, 0.758, 0.817),
    (0.297, 0.764, 0.810), (0.439, 0.777, 0.798), (0.543, 0.786, 0.791),
    (0.634, 0.792, 0.784), (0.702, 0.797, 0.777), (0.814, 0.802, 0.771),
    (0.960, 0.800, 0.775), (1.086, 0.793, 0.791), (1.184, 0.777, 0.789),
    (1.280, 0.741, 0.776),
)


def fit_doors(trim):
    for side, name in ((1, "Driver"), (-1, "Passenger")):
        shell = []
        for row in range(7):
            edges = []
            for z, glass_x, glass_y in BELT_LINE:
                shape = [
                    (glass_x, glass_y, (0.028, 0.030, 0.030)),
                    (glass_x - 0.024, glass_y - 0.013, (0.034, 0.036, 0.036)),
                    (min(glass_x - 0.045, 0.676), glass_y - 0.058, (0.027, 0.030, 0.031)),
                    (min(glass_x - 0.057, 0.667), 0.712, (0.022, 0.024, 0.025)),
                    (min(glass_x - 0.044, 0.651), 0.637, (0.016, 0.019, 0.020)),
                    (min(glass_x - 0.046, 0.632), 0.553, (0.019, 0.021, 0.022)),
                    (min(glass_x - 0.054, 0.595), 0.526, (0.018, 0.020, 0.021)),
                ]
                x, y, color = shape[row]
                edges.append(((side * x, y, z), color))
            shell.append(edges)
        trim.grid(f"{name} molded inner side trim", shell, "Cockpit | Charcoal leather", reverse=side < 0)

    # Hide the upper tips of the inner wheel housings from steep side views.
    for side, name in ((1, "Driver"), (-1, "Passenger")):
        rows = [
            [((side * 0.56, 0.532, z), (0.017, 0.019, 0.021)) for z in (0.50, 0.64, 0.80, 0.98, 1.15)],
            [((side * 0.63, 0.550, z), (0.019, 0.021, 0.023)) for z in (0.50, 0.64, 0.80, 0.98, 1.15)],
        ]
        trim.grid(f"{name} lined outer footwell", rows, "Cockpit | Carpet", reverse=side > 0)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    data = args.input.read_bytes()
    if hashlib.sha256(data).hexdigest() != BASELINE:
        parser.error("expected the unmodified Orange Lambo 0.1.5 GLB")
    model, binary = unpack_glb(data)
    trim = CabinMeshBuilder(model, binary)
    fit_dashboard(trim)
    fit_doors(trim)
    model["buffers"][0]["byteLength"] = len(binary)
    result = pack_glb(model, binary)
    args.output.write_bytes(result)
    print(f"{hashlib.sha256(result).hexdigest()}  {args.output}")


if __name__ == "__main__":
    main()
