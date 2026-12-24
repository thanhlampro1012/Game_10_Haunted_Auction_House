#!/usr/bin/env python3
"""Biên dịch đồng bộ 3 lớp chuẩn Rojo 7.4.4 cho Game 10: Haunted Auction House."""
from __future__ import annotations

import base64
import json
import math
import struct
from pathlib import Path
from typing import NamedTuple
from xml.sax.saxutils import escape

PROJECT_ROOT = Path(__file__).resolve().parent.parent
SRC_DIR = PROJECT_ROOT / "src"
PROJECT_NAME = "Game_10_Haunted_Auction_House"
RBXLX_OUT = PROJECT_ROOT / f"{PROJECT_NAME}_MVP.rbxlx"
RBXMX_OUT = PROJECT_ROOT / f"{PROJECT_NAME}_Package.rbxmx"
SOURCEMAP_OUT = PROJECT_ROOT / "sourcemap.json"


class RefGen:
    def __init__(self) -> None:
        self._n = 0

    def next(self) -> str:
        self._n += 1
        return f"RBX10{self._n:05d}"


def cdata_source(raw: str) -> str:
    return f"<![CDATA[{raw.replace(']]>', ']]]]><![CDATA[>')}]]>"


def rgb_f(r: int, g: int, b: int) -> tuple[float, float, float]:
    return (round(r / 255.0, 6), round(g / 255.0, 6), round(b / 255.0, 6))


MAT_ENUM = {
    "SmoothPlastic": 272,
    "Neon": 288,
    "Wood": 512,
    "WoodPlanks": 528,
    "Marble": 784,
    "Slate": 800,
    "Concrete": 816,
    "Metal": 1088,
    "Fabric": 1312,
}


class Ornament(NamedTuple):
    name: str
    size: tuple[float, float, float]
    position: tuple[float, float, float]
    finish: str
    tilt: float = 0
    roll: float = 0
    ball: bool = False
    yaw: float = 0


FINISHES = {
    "stone": ((57, 52, 68), "Slate"),
    "paleStone": ((122, 107, 106), "Marble"),
    "walnut": ((76, 38, 32), "Wood"),
    "ebony": ((38, 23, 29), "Wood"),
    "gold": ((224, 166, 66), "Metal"),
    "bronze": ((136, 78, 38), "Metal"),
    "velvet": ((108, 21, 48), "Fabric"),
    "enamel": ((35, 24, 53), "SmoothPlastic"),
    "amber": ((255, 188, 99), "Neon"),
    "violet": ((109, 40, 217), "Fabric"),
    "silver": ((203, 213, 225), "Metal"),
    "slateCoat": ((71, 85, 105), "Fabric"),
    "porcelain": ((241, 218, 196), "SmoothPlastic"),
}


def hall_decor() -> list[Ornament]:
    # Cột sát tường và các cặp sườn vòm nhọn, chừa trống lối đi hai bên.
    parts: list[Ornament] = []
    for side, x in (("West", -34.5), ("East", 34.5)):
        for i, z in enumerate((-30, -10, 10, 30), 1):
            key = f"{side}_{i}"
            parts.extend([
                Ornament("Plinth_" + key, (2.8, 1.2, 2.8), (x, 0.6, z), "paleStone"),
                Ornament("Pillar_" + key, (1.85, 15.6, 1.85), (x, 9, z), "stone"),
                Ornament("Capital_" + key, (2.7, 0.48, 2.7), (x, 11.5, z), "gold"),
            ])
            if i < 4:
                for dz, tilt in ((5, -31), (15, 31)):
                    parts.append(Ornament(f"Arch_{key}_{dz}", (1.2, 0.65, 11.7),
                                          (x, 14.5, z + dz), "walnut", tilt))
        parts.append(Ornament("Cornice_" + side, (2.6, 1.2, 72), (x, 17.4, 0), "walnut"))

    # Trần đặc giữ camera mặc định ở trong sảnh khi zoom ra.
    parts.append(Ornament("HallCeiling", (72, 0.6, 72), (0, 18.3, 0), "stone"))
    for z in (-22, 19.6, 31):
        parts.append(Ornament(f"RoofBeam_{z}", (69, 0.6, 0.8), (0, 17.7, z), "walnut"))

    # Sân khấu viền đồng, ba vòm bọc nhung sau kho.
    for i, x in enumerate((-16, 0, 16), 1):
        parts.extend([
            Ornament(f"Drape_{i}", (12, 10.6, 0.24), (x, 7.3, -35.7), "velvet"),
            Ornament(f"VaultLintel_{i}", (10.35, 0.32, 8.3), (x, 11.16, -24), "bronze"),
            Ornament(f"VaultSeal_{i}", (2.2, 2.2, 0.16), (x, 6, -19.9), "gold", roll=45),
            Ornament(f"VaultInset_{i}", (1.72, 1.72, 0.12), (x, 6, -19.79), "enamel", roll=45),
            Ornament(f"VaultKey_{i}", (0.32, 1.1, 0.1), (x, 6, -19.7), "gold"),
        ])
        for sign in (-1, 1):
            parts.append(Ornament(f"VaultRail_{i}_{sign}", (0.23, 9, 0.23), (x + sign * 4.53, 6.5, -19.9), "bronze"))
            parts.append(Ornament(f"StageArch_{i}_{sign}", (7.65, 0.4, 0.55),
                                  (x + 3.2 * sign, 12.5, -35.35), "gold", roll=-sign * 33))
    for side, x in (("Left", -27.8), ("Right", 27.8)):
        parts.append(Ornament("StageTrim_" + side, (0.4, 0.14, 17.2), (x, 2.07, -24), "gold"))
    for edge, z in (("Front", -15.2), ("Back", -32.8)):
        parts.append(Ornament("StageTrim_" + edge, (56, 0.14, 0.4), (0, 2.07, z), "gold"))

    # Bục nằm trong khe giữa kho B và C, búa gỗ có hai đai vàng.
    parts.extend([
        Ornament("AuctionPodium", (3.9, 3.1, 2.25), (8, 3.55, -17), "walnut"),
        Ornament("PodiumFoot", (4.45, 0.38, 2.6), (8, 2.19, -17), "bronze"),
        Ornament("PodiumTop", (4.7, 0.35, 2.7), (8, 5.275, -17), "ebony"),
        Ornament("PodiumLip", (4.75, 0.12, 2.75), (8, 5.05, -17), "gold"),
        Ornament("PodiumCrest", (1.35, 1.35, 0.11), (8, 3.7, -15.81), "gold", roll=45),
        Ornament("PodiumGem", (0.9, 0.9, 0.12), (8, 3.7, -15.73), "velvet", roll=45),
        Ornament("SoundBlock", (1.55, 0.19, 1.4), (6.95, 5.545, -16.8), "bronze"),
        Ornament("AuctionGavel", (0.78, 1.24, 0.78), (6.95, 6.26, -16.8), "ebony"),
        Ornament("GavelBandTop", (0.88, 0.16, 0.88), (6.95, 6.72, -16.8), "gold"),
        Ornament("GavelBandBase", (0.88, 0.16, 0.88), (6.95, 5.8, -16.8), "gold"),
        Ornament("GavelHandle", (2.65, 0.22, 0.22), (8.37, 5.95, -16.8), "walnut", roll=-14),
        Ornament("GavelGrip", (0.86, 0.32, 0.32), (9.34, 5.71, -16.8), "gold", roll=-14),
    ])

    # Một nguồn sáng thật ở tâm đèn. Các ngọn nến chỉ dùng Neon.
    parts.extend([
        Ornament("CeilingBeam", (69, 0.8, 1.3), (0, 17.5, -4), "ebony"),
        Ornament("ChandelierChain", (0.24, 3.2, 0.24), (0, 15.6, -4), "bronze"),
        Ornament("ChandelierCross", (8, 0.22, 0.34), (0, 14.2, -4), "gold"),
        Ornament("ChandelierRail", (0.34, 0.22, 8), (0, 14.2, -4), "gold"),
        Ornament("ChandelierCrown", (1.9, 0.32, 1.9), (0, 14, -4), "bronze"),
        Ornament("Chandelier", (1.85, 1.85, 1.85), (0, 13.3, -4), "amber", ball=True),
    ])
    for i, (x, z) in enumerate(((-3.8, -4), (3.8, -4), (0, -7.8), (0, -0.2)), 1):
        parts.append(Ornament(f"CandleCup_{i}", (0.72, 0.32, 0.72), (x, 14.4, z), "bronze"))
        parts.append(Ornament(f"Candle_{i}", (0.36, 1, 0.36), (x, 15, z), "amber"))

    # Hai bảng xếp hạng gắn tường Tây/Đông gần sân khấu, đặt dưới vòm (y=1.4..11.0 < arch 11.21).
    parts.extend([
        Ornament("Leaderboard_Coins", (14.5, 9.6, 0.28), (-35.4, 6.2, -20), "enamel", yaw=-90),
        Ornament("BoardFrame_Coins", (14.95, 10.05, 0.14), (-35.56, 6.2, -20), "gold", yaw=-90),
        Ornament("Leaderboard_Purified", (14.5, 9.6, 0.28), (35.4, 6.2, -20), "enamel", yaw=90),
        Ornament("BoardFrame_Purified", (14.95, 10.05, 0.14), (35.56, 6.2, -20), "gold", yaw=90),
    ])

    # 3 AI Bot đối thủ đứng ở lối xem đấu giá, cầm bảng số đấu giá.
    for bot_name, bx, bz, coat, hat in (
        ("BaronVex", -9, -9, "velvet", "gold"),
        ("LadyMira", 0, -10.5, "violet", "silver"),
        ("CheapBob", 9, -9, "slateCoat", "bronze"),
    ):
        parts.extend([
            Ornament(f"BotBody_{bot_name}", (2.1, 3.3, 1.3), (bx, 1.65, bz), coat),
            Ornament(f"BotHead_{bot_name}", (1.35, 1.35, 1.35), (bx, 3.95, bz), "porcelain", ball=True),
            Ornament(f"BotHat_{bot_name}", (1.6, 0.65, 1.6), (bx, 4.7, bz), hat),
            Ornament(f"BotPaddle_{bot_name}", (0.95, 1.25, 0.18), (bx + 1.25, 3.6, bz - 0.3), "paleStone"),
        ])

    gallery_positions = [
        (-24, 16), (-8, 16), (8, 16), (24, 16),
        (-24, 2), (24, 2), (-24, 29), (24, 29),
    ]
    for i, (x, gz) in enumerate(gallery_positions, 1):
        sz = gz + 3.6
        parts.extend([
            Ornament(f"GallerySign_{i}", (11, 2, 0.3), (x, 7.83, sz), "enamel"),
            Ornament(f"SignCrown_{i}", (11.35, 0.12, 0.4), (x, 8.89, sz), "gold"),
            Ornament(f"SignSill_{i}", (11.35, 0.12, 0.4), (x, 6.77, sz), "gold"),
            Ornament(f"SignLeft_{i}", (0.09, 8.54, 0.09), (x - 4.6, 13.18, sz), "bronze"),
            Ornament(f"SignRight_{i}", (0.09, 8.54, 0.09), (x + 4.6, 13.18, sz), "bronze"),
        ])
    if len({p.name for p in parts}) != len(parts):
        raise ValueError("Duplicate hall decoration")
    return parts


def sync_hall_decor(parts: list[Ornament]) -> None:
    """Cùng một danh sách cho XML và hai bản Luau. Chỉ ghi khi nội dung thay đổi."""
    builder = SRC_DIR / "server" / "MapBuilder.luau"
    bar = PROJECT_ROOT / "STUDIO_COMMAND_BAR_BUILD_MAP.luau"
    source = builder.read_text(encoding="utf-8")
    lines = ["\t-- Tự sinh từ hall_decor() trong tools/build_roblox_artifacts.py"]
    for key, (rgb, _) in FINISHES.items():
        lines.append(f"\tlocal {key} = Color3.fromRGB{rgb}")
    for part in parts:
        mat = FINISHES[part.finish][1]
        if part.tilt or part.roll or part.ball or part.yaw:
            angles = f", {part.tilt}, {part.roll}, {'true' if part.ball else 'false'}, {part.yaw}"
        else:
            angles = ""
        lines.append(f'\tplace("{part.name}", Vector3.new{part.size}, Vector3.new{part.position}, '
                     f'{part.finish}, Enum.Material.{mat}{angles})')

    def replace_block(text: str, start: str, end: str, body: str) -> str:
        if text.count(start) != 1 or text.count(end) != 1:
            raise ValueError(f"Missing or ambiguous marker: {start}")
        first = text.index(start) + len(start)
        return text[:first] + "\n" + body + "\n" + text[text.index(end, first):]

    updated = replace_block(source, "-- BEGIN GENERATED PARTS", "\t-- END GENERATED PARTS", "\n".join(lines))
    start, end = "-- BEGIN HALL DECOR", "-- END HALL DECOR"
    helper = updated.split(start, 1)[1].split(end, 1)[0].strip()
    command = bar.read_text(encoding="utf-8")
    synced = replace_block(command, start, end, helper)
    if updated != source:
        builder.write_text(updated, encoding="utf-8", newline="\n")
    if synced != command:
        bar.write_text(synced, encoding="utf-8", newline="\n")


def ornament_children(ref: RefGen, part: Ornament) -> str:
    if part.name == "Chandelier":
        r, g, b = rgb_f(*FINISHES[part.finish][0])
        return f"""      <Item class="PointLight" referent="{ref.next()}">
        <Properties><string name="Name">WarmLight</string><float name="Brightness">1.8</float>
          <float name="Range">32</float><bool name="Shadows">false</bool>
          <Color3 name="Color"><R>{r}</R><G>{g}</G><B>{b}</B></Color3></Properties>
      </Item>
"""
    if part.name.startswith("Leaderboard_"):
        return f"""      <Item class="SurfaceGui" referent="{ref.next()}">
        <Properties><string name="Name">Rankings</string><token name="Face">5</token>
          <token name="SizingMode">0</token><Vector2 name="CanvasSize"><X>960</X><Y>780</Y></Vector2>
          <float name="LightInfluence">0</float></Properties>
      </Item>
"""
    if not part.name.startswith("GallerySign_"):
        return ""
    number = part.name.split("_")[-1]
    r, g, b = rgb_f(255, 225, 159)
    return "".join(f"""      <Item class="SurfaceGui" referent="{ref.next()}">
        <Properties><string name="Name">{face}</string><token name="Face">{token}</token>
          <token name="SizingMode">0</token><Vector2 name="CanvasSize"><X>640</X><Y>116</Y></Vector2><float name="LightInfluence">0</float></Properties>
        <Item class="TextLabel" referent="{ref.next()}">
          <Properties><string name="Name">GalleryName</string><string name="Text">{number}</string>
            <UDim2 name="Size"><XS>1</XS><XO>0</XO><YS>1</YS><YO>0</YO></UDim2>
            <float name="BackgroundTransparency">1</float><bool name="TextScaled">true</bool>
            <Color3 name="TextColor3"><R>{r}</R><G>{g}</G><B>{b}</B></Color3></Properties>
        </Item>
      </Item>
""" for face, token in (("Front", 5), ("Back", 2)))


def part_xml(
    ref: RefGen,
    cls: str,
    name: str,
    size: tuple[float, float, float],
    pos: tuple[float, float, float],
    rgb: tuple[int, int, int],
    mat: str = "SmoothPlastic",
    collide: bool = True,
    transp: float = 0.0,
    shape: int | None = None,
    decor: Ornament | None = None,
) -> str:
    packed_color = int.from_bytes(bytes((255, *rgb)), "big")
    flags = ""
    children = ""
    rotation = ("<R00>1</R00><R01>0</R01><R02>0</R02>"
                "<R10>0</R10><R11>1</R11><R12>0</R12>"
                "<R20>0</R20><R21>0</R21><R22>1</R22>")
    if name.startswith(("Vault_", "VaultBeacon_")):
        # AttributesSerialize: một thuộc tính Float64, cùng VaultIndex như MapBuilder.
        raw = struct.pack("<II10sBd", 1, 10, b"VaultIndex", 6, int(name.split("_")[-1]))
        flags = f'<BinaryString name="AttributesSerialize">{base64.b64encode(raw).decode()}</BinaryString>'
    if decor:
        collide = name == "HallCeiling"
        flags = '<bool name="CanTouch">false</bool><bool name="CastShadow">false</bool>'
        flags += f'<bool name="CanQuery">{str(collide).lower()}</bool>'
        children = ornament_children(ref, decor)
        if decor.tilt or decor.roll or decor.yaw:
            a, b, c = math.radians(decor.tilt), math.radians(decor.yaw), math.radians(decor.roll)
            ca, sa = math.cos(a), math.sin(a)
            cb, sb = math.cos(b), math.sin(b)
            cc, sc = math.cos(c), math.sin(c)
            matrix = (
                (cb * cc, -cb * sc, sb),
                (sa * sb * cc + ca * sc, -sa * sb * sc + ca * cc, -sa * cb),
                (-ca * sb * cc + sa * sc, ca * sb * sc + sa * cc, ca * cb),
            )
            rotation = "".join(f"<R{i}{j}>{v:.9f}</R{i}{j}>" for i, row in enumerate(matrix) for j, v in enumerate(row))
    shape_tag = f"\n        <token name=\"shape\">{shape}</token>" if shape is not None else ""
    spawn_tags = "\n        <bool name=\"Neutral\">true</bool>\n        <bool name=\"Enabled\">true</bool>" if cls == "SpawnLocation" else ""
    return f"""    <Item class="{cls}" referent="{ref.next()}">
      <Properties>
        <string name="Name">{escape(name)}</string>
        <bool name="Anchored">true</bool>{flags}
        <bool name="CanCollide">{'true' if collide else 'false'}</bool>
        <float name="Transparency">{transp:.3f}</float>
        <token name="Material">{MAT_ENUM.get(mat, 272)}</token>{shape_tag}{spawn_tags}
        <token name="TopSurface">0</token>
        <token name="BottomSurface">0</token>
        <Color3uint8 name="Color3uint8">{packed_color}</Color3uint8>
        <Vector3 name="size"><X>{size[0]:.3f}</X><Y>{size[1]:.3f}</Y><Z>{size[2]:.3f}</Z></Vector3>
        <CoordinateFrame name="CFrame">
          <X>{pos[0]:.3f}</X><Y>{pos[1]:.3f}</Y><Z>{pos[2]:.3f}</Z>
          {rotation}
        </CoordinateFrame>
      </Properties>
{children}    </Item>
"""


def script_xml(ref: RefGen, cls: str, name: str, source: str, children: str = "") -> str:
    return f"""    <Item class="{cls}" referent="{ref.next()}">
      <Properties>
        <string name="Name">{escape(name)}</string>
        <ProtectedString name="Source">{cdata_source(source)}</ProtectedString>
      </Properties>
{children}    </Item>
"""


def build_map_xml(ref: RefGen, decorations: list[Ornament]) -> str:
    parts = [
        part_xml(ref, "Part", "GrandHallFloor", (76, 1, 76), (0, -0.5, 0), (82, 58, 42), "WoodPlanks"),
        part_xml(ref, "Part", "StageCarpet", (54, 0.2, 22), (0, 0.1, -22), (127, 29, 29), "Fabric", False),
        part_xml(ref, "Part", "NorthWall", (76, 18, 2), (0, 9, -37), (58, 48, 42), "Slate"),
        part_xml(ref, "Part", "SouthWall", (76, 18, 2), (0, 9, 37), (58, 48, 42), "Slate"),
        part_xml(ref, "Part", "WestWall", (2, 18, 76), (-37, 9, 0), (58, 48, 42), "Slate"),
        part_xml(ref, "Part", "EastWall", (2, 18, 76), (37, 9, 0), (58, 48, 42), "Slate"),
        part_xml(ref, "Part", "StagePlatform", (56, 2, 18), (0, 1, -24), (108, 76, 52), "Wood"),
        part_xml(ref, "Part", "SealingAltarBase", (10, 1.5, 10), (0, 0.75, 2), (30, 41, 59), "Slate"),
        part_xml(ref, "Part", "SealingAltarRing", (7.5, 0.35, 7.5), (0, 1.65, 2), (56, 189, 248), "Neon", False),
        part_xml(ref, "SpawnLocation", "AuctionSpawn", (8, 1, 8), (0, 0.5, 29), (245, 158, 11), "SmoothPlastic"),
    ]
    for v_idx, vx in enumerate((-16, 0, 16), start=1):
        parts.append(part_xml(ref, "Part", f"Vault_{v_idx}", (10, 9, 8), (vx, 6.5, -24), (71, 85, 105), "Metal"))
        parts.append(part_xml(ref, "Part", f"VaultBeacon_{v_idx}", (6, 0.7, 0.5), (vx, 9.7, -19.9), (250, 204, 21), "Neon", False))
    for g_idx, (gx, gz) in enumerate((
        (-24, 16), (-8, 16), (8, 16), (24, 16),
        (-24, 2), (24, 2), (-24, 29), (24, 29),
    ), start=1):
        parts.append(part_xml(ref, "Part", f"GalleryBase_{g_idx}", (12, 0.4, 10), (gx, 0.2, gz), (51, 65, 85), "SmoothPlastic"))
        for p_idx in range(1, 4):
            ox = (p_idx - 2) * 3.5
            parts.append(part_xml(ref, "Part", f"Pedestal_{g_idx}_{p_idx}", (2.2, 2.4, 2.2), (gx + ox, 1.4, gz), (226, 232, 240), "Marble"))
            parts.append(part_xml(ref, "Part", f"RelicOrb_{g_idx}_{p_idx}", (1.5, 1.5, 1.5), (gx + ox, 3.4, gz), (148, 163, 184), "Neon", False, 0.75, 0))
    for part in decorations:
        rgb, material = FINISHES[part.finish]
        parts.append(part_xml(ref, "Part", part.name, part.size, part.position, rgb, material,
                              collide=False, shape=0 if part.ball else None, decor=part))
    return f"""    <Item class="Folder" referent="{ref.next()}">
      <Properties><string name="Name">HauntedAuctionMap</string></Properties>
{''.join(parts)}    </Item>
"""


def build_code_sections(ref: RefGen) -> tuple[str, str, str]:
    shared_items = "".join(
        script_xml(ref, "ModuleScript", p.stem, p.read_text(encoding="utf-8"))
        for p in sorted((SRC_DIR / "shared").glob("*.luau"))
    )
    shared_xml = f"""    <Item class="Folder" referent="{ref.next()}">
      <Properties><string name="Name">Shared</string></Properties>
{shared_items}    </Item>
"""
    server_init = (SRC_DIR / "server" / "init.server.luau").read_text(encoding="utf-8")
    server_children = "".join(
        script_xml(ref, "ModuleScript", p.stem, p.read_text(encoding="utf-8"))
        for p in sorted((SRC_DIR / "server").glob("*.luau"))
        if p.name != "init.server.luau"
    )
    server_xml = script_xml(ref, "Script", "Server", server_init, server_children)

    client_init = (SRC_DIR / "client" / "init.client.luau").read_text(encoding="utf-8")
    client_children = "".join(
        script_xml(ref, "ModuleScript", p.stem, p.read_text(encoding="utf-8"))
        for p in sorted((SRC_DIR / "client").glob("*.luau"))
        if p.name != "init.client.luau"
    )
    client_xml = script_xml(ref, "LocalScript", "Client", client_init, client_children)
    return shared_xml, server_xml, client_xml


def main() -> None:
    ref1 = RefGen()
    decorations = hall_decor()
    sync_hall_decor(decorations)
    map_xml = build_map_xml(ref1, decorations)
    sh1, sv1, cl1 = build_code_sections(ref1)
    ar, ag, ab = rgb_f(140, 128, 112)
    oar, oag, oab = rgb_f(165, 160, 150)

    rbxlx = f"""<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
  <External>null</External>
  <External>nil</External>
  <Item class="Workspace" referent="{ref1.next()}">
    <Properties><string name="Name">Workspace</string><float name="Gravity">196.2</float><bool name="StreamingEnabled">false</bool></Properties>
{map_xml}  </Item>
  <Item class="Lighting" referent="{ref1.next()}">
    <Properties><string name="Name">Lighting</string><float name="Brightness">2.4</float><float name="ClockTime">14.0</float><Color3 name="Ambient"><R>{ar}</R><G>{ag}</G><B>{ab}</B></Color3><Color3 name="OutdoorAmbient"><R>{oar}</R><G>{oag}</G><B>{oab}</B></Color3></Properties>
  </Item>
  <Item class="ReplicatedStorage" referent="{ref1.next()}">
    <Properties><string name="Name">ReplicatedStorage</string></Properties>
{sh1}  </Item>
  <Item class="ServerScriptService" referent="{ref1.next()}">
    <Properties><string name="Name">ServerScriptService</string></Properties>
{sv1}  </Item>
  <Item class="StarterPlayer" referent="{ref1.next()}">
    <Properties><string name="Name">StarterPlayer</string></Properties>
    <Item class="StarterPlayerScripts" referent="{ref1.next()}">
      <Properties><string name="Name">StarterPlayerScripts</string></Properties>
{cl1}    </Item>
  </Item>
</roblox>
"""
    RBXLX_OUT.write_text(rbxlx, encoding="utf-8", newline="\n")

    ref2 = RefGen()
    sh2, sv2, cl2 = build_code_sections(ref2)
    rbxmx = f"""<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
  <External>null</External>
  <External>nil</External>
  <Item class="Folder" referent="{ref2.next()}">
    <Properties><string name="Name">{PROJECT_NAME}_Package</string></Properties>
{sh2}{sv2}{cl2}  </Item>
</roblox>
"""
    RBXMX_OUT.write_text(rbxmx, encoding="utf-8", newline="\n")

    sourcemap = {
        "name": PROJECT_NAME,
        "className": "DataModel",
        "children": [
            {
                "name": "ReplicatedStorage",
                "className": "ReplicatedStorage",
                "children": [
                    {
                        "name": "Shared",
                        "className": "Folder",
                        "filePaths": ["src/shared"],
                        "children": [{"name": p.stem, "className": "ModuleScript", "filePaths": [f"src/shared/{p.name}"]} for p in sorted((SRC_DIR / "shared").glob("*.luau"))],
                    }
                ],
            },
            {
                "name": "ServerScriptService",
                "className": "ServerScriptService",
                "children": [
                    {
                        "name": "Server",
                        "className": "Script",
                        "filePaths": ["src/server", "src/server/init.server.luau"],
                        "children": [{"name": p.stem, "className": "ModuleScript", "filePaths": [f"src/server/{p.name}"]} for p in sorted((SRC_DIR / "server").glob("*.luau")) if p.name != "init.server.luau"],
                    }
                ],
            },
            {
                "name": "StarterPlayer",
                "className": "StarterPlayer",
                "children": [
                    {
                        "name": "StarterPlayerScripts",
                        "className": "StarterPlayerScripts",
                        "children": [
                            {
                                "name": "Client",
                                "className": "LocalScript",
                                "filePaths": ["src/client", "src/client/init.client.luau"],
                                "children": [{"name": p.stem, "className": "ModuleScript", "filePaths": [f"src/client/{p.name}"]} for p in sorted((SRC_DIR / "client").glob("*.luau")) if p.name != "init.client.luau"],
                            }
                        ],
                    }
                ],
            },
        ],
    }
    SOURCEMAP_OUT.write_text(json.dumps(sourcemap, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")
    print(f"[OK] Built {RBXLX_OUT.name} ({RBXLX_OUT.stat().st_size / 1024:.1f} KB), {RBXMX_OUT.name}, sourcemap.json")


if __name__ == "__main__":
    main()
