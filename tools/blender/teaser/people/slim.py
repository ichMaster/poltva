"""Makes an exported model smaller: weights of bones and colours of points need one byte, not four or two."""

import json
import struct

import numpy as np

KINDS = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
BYTE = 5121


def _bytes_of(values, name):
    if name.startswith("WEIGHTS"):
        whole = np.floor(values * 255.0 + 1e-4)
        # What was rounded off goes to the strongest bone.
        rest = 255 - whole.sum(axis=1)
        whole[np.arange(len(whole)), values.argmax(axis=1)] += rest
        return whole.astype(np.uint8)
    return np.round(values / 257.0).astype(np.uint8)


def slim(path):
    data = path.read_bytes()
    long = struct.unpack("<I", data[12:16])[0]
    model = json.loads(data[20:20 + long])
    binary = data[28 + long:]
    views, accessors = model["bufferViews"], model["accessors"]
    smaller = {}
    for mesh in model["meshes"]:
        for part in mesh["primitives"]:
            for name, index in part["attributes"].items():
                accessor = accessors[index]
                if name.startswith(("WEIGHTS", "COLOR")) and accessor["componentType"] != BYTE and accessor["type"] == "VEC4":
                    smaller[accessor["bufferView"]] = (name, index)
    out = bytearray()
    for number, view in enumerate(views):
        start = view.get("byteOffset", 0)
        piece = binary[start:start + view["byteLength"]]
        if number in smaller:
            name, index = smaller[number]
            accessor = accessors[index]
            values = np.frombuffer(piece, dtype=KINDS[accessor["componentType"]]).reshape(accessor["count"], WIDTH[accessor["type"]])
            piece = _bytes_of(values.astype(float), name).tobytes()
            accessor["componentType"], accessor["normalized"] = BYTE, True
            accessor.pop("min", None)
            accessor.pop("max", None)
        view["byteOffset"], view["byteLength"] = len(out), len(piece)
        out += piece + b"\0" * (-len(piece) % 4)
    model["buffers"] = [{"byteLength": len(out)}]
    text = json.dumps(model, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(out)) + struct.pack("<I4s", len(text), b"JSON") + text
                     + struct.pack("<I4s", len(out), b"BIN\0") + bytes(out))
