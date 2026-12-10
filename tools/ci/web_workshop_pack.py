#!/usr/bin/env python3
"""Keep workshop-only geometry out of the initial Godot 4.7 Web download."""

from dataclasses import dataclass
import hashlib
import json
from pathlib import Path
import re
import struct
import sys


HEADER_SIZE = 112
ENTRY = struct.Struct("<QQ16sI")
GEOMETRY = ("assets/meshes/", "assets/materials/", "assets/construction_kit/meshes/",
            "assets/modular_humanoid/meshes/")
LOADER_ANCHOR = "const engine = new Engine(GODOT_CONFIG);"


@dataclass(frozen=True)
class Pack:
    header: bytes
    files: dict[str, bytes]

    @classmethod
    def parse(cls, data: bytes):
        # PCK v4, relative offsets, no directory or entry encryption. Refuse a new
        # format instead of silently emitting a pack the pinned engine cannot read.
        header = data[:HEADER_SIZE]
        if len(header) != HEADER_SIZE or struct.unpack_from("<4s5I", header) != (b"GDPC", 4, 4, 7, 2, 2):
            raise ValueError("Expected a plain Godot 4.7.2 PCK v4")
        base, directory = struct.unpack_from("<QQ", header, 24)
        if not HEADER_SIZE <= base <= directory <= len(data) - 4:
            raise ValueError("Invalid PCK directory")
        count, = struct.unpack_from("<I", data, directory)
        cursor = directory + 4
        files = {}
        for _ in range(count):
            name_len, = struct.unpack_from("<I", data, cursor)
            cursor += 4
            name = data[cursor:cursor + name_len].rstrip(b"\0").decode("utf-8")
            cursor += name_len
            offset, size, checksum, flags = ENTRY.unpack_from(data, cursor)
            cursor += ENTRY.size
            contents = data[base + offset:base + offset + size]
            if (not name or name in files or name_len % 4 or flags or offset % 16
                    or base + offset + size > directory or hashlib.md5(contents).digest() != checksum):
                raise ValueError(f"Invalid or unsupported PCK entry: {name}")
            files[name] = contents
        if cursor != len(data):
            raise ValueError("Unexpected PCK directory trailer")
        return cls(header, files)

    def encode(self):
        result = bytearray(self.header)
        directory = bytearray(struct.pack("<I", len(self.files)))
        for name, contents in self.files.items():
            path = name.encode("utf-8")
            path += b"\0" * (-len(path) % 4)
            directory.extend(struct.pack("<I", len(path)))
            directory.extend(path)
            directory.extend(ENTRY.pack(len(result) - HEADER_SIZE, len(contents), hashlib.md5(contents).digest(), 0))
            result.extend(contents)
            result.extend(b"\0" * (-len(result) % 16))
        struct.pack_into("<QQ", result, 24, HEADER_SIZE, len(result))
        result.extend(directory)
        return bytes(result)


def workshop_only(name: str) -> bool:
    return name.startswith(GEOMETRY) or (name.startswith(".godot/imported/") and name.endswith(".mesh"))


def add_loader(html: str, pack_name: str, pack_size: int, workshop_size: int) -> str:
    config = re.search(r"^const GODOT_CONFIG = (\{.+\});$", html, re.MULTILINE)
    if config is None or html.count(LOADER_ANCHOR) != 1 or html.count("<head>") != 1:
        raise ValueError("Unrecognized Godot Web loader")
    settings = json.loads(config[1])
    settings["fileSizes"]["index.pck"] = pack_size
    html = html[:config.start(1)] + json.dumps(settings, separators=(",", ":")) + html[config.end(1):]
    html = html.replace("<head>", '<head>\n'
        '\t<link rel="preload" as="fetch" href="index.wasm" crossorigin="anonymous">\n'
        '\t<link rel="preload" as="fetch" href="index.pck" crossorigin="anonymous">', 1)
    # The engine writes the completed response to its virtual user:// filesystem.
    # Fetch only after a navigation action, avoiding competition with the first frame.
    bridge = f"""
window.__ssokWorkshop = {{
    async prepare(path, done) {{
        const timeout = new AbortController();
        const timer = setTimeout(() => timeout.abort(), 90000);
        let copied = false;
        try {{
            const response = await fetch({json.dumps(pack_name)}, {{signal: timeout.signal}});
            if (!response.ok) throw new Error(`Workshop download: ${{response.status}}`);
            const buffer = await response.arrayBuffer();
            if (buffer.byteLength !== {workshop_size}) throw new Error('Incomplete workshop pack');
            engine.copyToFS(path, buffer);
            copied = true;
        }} catch (_) {{
            // The app displays its localized recovery screen.
        }} finally {{
            clearTimeout(timer);
        }}
        done(copied);
    }}
}};
"""
    return html.replace(LOADER_ANCHOR, LOADER_ANCHOR + bridge, 1)


def split_web_pack(folder: Path) -> Path:
    primary_path = folder / "index.pck"
    html_path = folder / "index.html"
    original = Pack.parse(primary_path.read_bytes())
    startup, workshop = {}, {}
    for name, contents in original.files.items():
        (workshop if workshop_only(name) else startup)[name] = contents
    if "project.binary" not in startup or not workshop:
        raise ValueError("Web export has no project settings or workshop geometry")
    initial_data = Pack(original.header, startup).encode()
    workshop_data = Pack(original.header, workshop).encode()
    initial_readback = Pack.parse(initial_data).files
    workshop_readback = Pack.parse(workshop_data).files
    if initial_readback.keys() & workshop_readback.keys() or initial_readback | workshop_readback != original.files:
        raise ValueError("Web pack split lost or changed exported files")
    name = f"workshop-{hashlib.sha256(workshop_data).hexdigest()[:16]}.pck"
    html = add_loader(html_path.read_text(encoding="utf-8"), name, len(initial_data), len(workshop_data))
    path = folder / name
    path.write_bytes(workshop_data)
    primary_path.write_bytes(initial_data)
    html_path.write_text(html, encoding="utf-8", newline="\n")
    return path


if __name__ == "__main__":
    print(split_web_pack(Path(sys.argv[1])))
