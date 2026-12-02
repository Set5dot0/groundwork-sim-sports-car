"""Give the coupe's rear calipers separately addressable wheel-pivot meshes."""

import argparse
from pathlib import Path

from steer_front_calipers import update_model


REAR_CALIPERS = (
    ("WheelRightRear", "Rear Left Graphite Brake Caliper", "OrangeCoupeCaliperRightRear"),
    ("WheelLeftRear", "Rear Right Graphite Brake Caliper", "OrangeCoupeCaliperLeftRear"),
)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("original", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    args.output.write_bytes(update_model(args.original.read_bytes(), REAR_CALIPERS))
