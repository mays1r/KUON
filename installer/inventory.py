"""Build/check the release inventory. Run this file after editing kuon/."""

import json
from pathlib import Path
import sys

SOURCE = Path(__file__).resolve().parents[1] / "kuon"
INVENTORY = Path(__file__).with_name("payload.json")
sys.path.insert(0, str(SOURCE / "lib"))
from manifest import MARKER, PATTERN, contents, digest, directories, validate, build as build_tree


def build(source=SOURCE):
    return build_tree(source)


def verified_source(source=SOURCE):
    expected = validate(json.loads(INVENTORY.read_bytes()))
    if build(source) != expected:
        raise ValueError("Source files differ from installer/payload.json. Check the checkout.")
    return expected


if __name__ == "__main__":
    INVENTORY.write_bytes(contents(build()))
