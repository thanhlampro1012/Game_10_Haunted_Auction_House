#!/usr/bin/env python3
"""Kiểm định 12 lớp toàn diện cho Game 10: Haunted Auction House."""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROJECT_NAME = "Game_10_Haunted_Auction_House"
REQUIRED_FILES = [
    ".luaurc", "rokit.toml", "selene.toml", "default.project.json", ".vscode/tasks.json", ".gitignore",
    "README.md", "AGENTS.md", "GDD_CHI_TIET.md", "MASTER_PROMPTS_5_PHA_ANTI_IDE.md", "QA_RELEASE_CHECKLIST.md",
    "STUDIO_COMMAND_BAR_BUILD_MAP.luau",
    f"{PROJECT_NAME}_MVP.rbxlx", f"{PROJECT_NAME}_Package.rbxmx", "sourcemap.json",
    "src/shared/GameTypes.luau", "src/shared/RemoteNames.luau", "src/shared/Localization.luau",
    "src/shared/GameConfig.luau", "src/shared/MonetizationConfig.luau",
    "src/server/MapBuilder.luau", "src/server/SecurityGuard.luau", "src/server/DataProfileService.luau",
    "src/server/MonetizationService.luau", "src/server/AuctionAndHauntService.luau", "src/server/init.server.luau",
    "src/client/EffectsAndAudioController.luau", "src/client/HudController.luau", "src/client/HudLayout.luau",
    "src/client/WaypointController.luau", "src/client/init.client.luau",
    "tests/run.luau",
    "src/server/BadgeAndCodexService.luau", "src/server/TradeService.luau", "src/server/LeaderboardService.luau",
    "src/server/TradeJournal.luau",
    "src/client/CodexPanel.luau", "src/client/TradePanel.luau", "src/client/OnboardingGuide.luau",
    "src/client/RelicModelBuilder.luau", "src/client/WorldAnimator.luau",
    "src/server/TelemetryService.luau", "GO_LIVE.md",
    "tools/test_remote_guards.py", "tools/tests/remote_guard.luau",
    "tools/build_roblox_artifacts.py", "tools/verify_project.py",
]


def extract_scripts(xml_path: Path) -> dict[str, str]:
    out: dict[str, str] = {}
    for item in ET.parse(xml_path).getroot().iter("Item"):
        cls = item.attrib.get("class")
        if cls in ("ModuleScript", "Script", "LocalScript"):
            props = item.find("Properties")
            if props is None:
                continue
            ne = props.find("string[@name='Name']")
            se = props.find("ProtectedString[@name='Source']")
            if ne is not None and se is not None and ne.text:
                assert f"{cls}:{ne.text}" not in out, f"Duplicate script: {ne.text}"
                out[f"{cls}:{ne.text}"] = se.text or ""
    return out


def _env() -> dict[str, str]:
    e = os.environ.copy()
    e["PATH"] = f"{Path.home() / '.rokit' / 'bin'}{os.pathsep}{e.get('PATH', '')}"
    return e


def check_artifacts() -> None:
    # Rebuild outside the workspace. A stale place, package, map helper or sourcemap must fail.
    builder = "tools/build_roblox_artifacts.py"
    bar = "STUDIO_COMMAND_BAR_BUILD_MAP.luau"
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / "tools").mkdir()
        shutil.copytree(ROOT / "src", root / "src")
        for name in (builder, bar):
            shutil.copyfile(ROOT / name, root / name)
        subprocess.run([sys.executable, builder], cwd=root, check=True, stdout=subprocess.DEVNULL)
        for name in (bar, "src/server/MapBuilder.luau", "sourcemap.json",
                     f"{PROJECT_NAME}_MVP.rbxlx", f"{PROJECT_NAME}_Package.rbxmx"):
            assert (ROOT / name).read_bytes() == (root / name).read_bytes(), f"Out of sync: {name}"


def check_map(tree: ET.ElementTree) -> None:
    folders = [item for item in tree.findall("./Item[@class='Workspace']/Item[@class='Folder']")
               if item.findtext("Properties/string[@name='Name']") == "HauntedAuctionMap"]
    assert len(folders) == 1, "Expected Workspace.HauntedAuctionMap"
    items = folders[0].findall("Item")
    parts = {it.findtext("Properties/string[@name='Name']"): it for it in items}
    assert len(parts) == len(items) and None not in parts, "Duplicate or unnamed map item"
    positions = {"AuctionSpawn": (0, 0.5, 29), "SealingAltarBase": (0, 0.75, 2),
                 "SealingAltarRing": (0, 1.65, 2)}
    for i, x in enumerate((-16, 0, 16), 1):
        positions[f"Vault_{i}"] = (x, 6.5, -24)
        positions[f"VaultBeacon_{i}"] = (x, 9.7, -19.9)
    galleries = ((-24, 16), (-8, 16), (8, 16), (24, 16), (-24, 2), (24, 2), (-24, 29), (24, 29))
    for g, (x, z) in enumerate(galleries, 1):
        positions[f"GalleryBase_{g}"] = (x, 0.2, z)
        for p in range(1, 4):
            offset = (p - 2) * 3.5
            positions[f"Pedestal_{g}_{p}"] = (x + offset, 1.4, z)
            positions[f"RelicOrb_{g}_{p}"] = (x + offset, 3.4, z)
    for name, expected in positions.items():
        cls = "SpawnLocation" if name == "AuctionSpawn" else "Part"
        assert name in parts and parts[name].get("class") == cls, name
        frame = parts[name].find("Properties/CoordinateFrame[@name='CFrame']")
        assert frame is not None and tuple(float(frame.findtext(k)) for k in "XYZ") == expected, name
    config = (ROOT / "src/shared/GameConfig.luau").read_text(encoding="utf-8")
    assert 'MAP_FOLDER_NAME = "HauntedAuctionMap"' in config
    vault_block = config.split("VAULT_POSITIONS = {", 1)[1].split("}", 1)[0]
    assert re.findall(r"Vector3\.new\(([^)]+)\)", vault_block) == [f"{x}, 4.5, -24" for x in (-16, 0, 16)], "VAULT_POSITIONS"
    gallery_block = config.split("GALLERY_ORIGINS = {", 1)[1].split("}", 1)[0]
    assert re.findall(r"Vector3\.new\(([^)]+)\)", gallery_block) == [f"{x}, 0.5, {z}" for x, z in galleries], "GALLERY_ORIGINS"
    assert "SEALING_ALTAR_POS = Vector3.new(0, 1.5, 2)" in config
    for path in ("src/server/MapBuilder.luau", "STUDIO_COMMAND_BAR_BUILD_MAP.luau"):
        code = (ROOT / path).read_text(encoding="utf-8")
        for name in positions:
            prefix = re.sub(r"\d+(_\d+)?$", "", name)
            assert f'"{prefix}"' in code, f"{path} missing {prefix}"
        vectors = (("vPos + Vector3.new(0, 2, 0)", "vPos + Vector3.new(0, 5.2, 4.1)",
                    "altarPos.X, 0.75, altarPos.Z", "altarPos.X, 1.65, altarPos.Z", "gPos.X, 0.2, gPos.Z",
                    "gPos.X + offsetX, 1.4, gPos.Z", "gPos.X + offsetX, 3.4, gPos.Z")
                   if path.startswith("src/") else
                   ("vaultXs = { -16, 0, 16 }", "galleryOrigins = {", "vx, 6.5, -24",
                    "vx, 9.7, -19.9", "0, 0.75, 2", "0, 1.65, 2", "gp.X, 0.2, gp.Z",
                    "gp.X + ox, 1.4, gp.Z", "gp.X + ox, 3.4, gp.Z"))
        for expr in (*vectors, "for pIdx = 1, 3 do", "(pIdx - 2) * 3.5"):
            assert expr in code, f"{path} missing {expr}"
        assert "spawn.Neutral = true" in code and "spawn.Position = Vector3.new(0, 0.5, 29)" in code


def check_remotes(server: dict[str, str]) -> None:
    source = (ROOT / "src/shared/RemoteNames.luau").read_text(encoding="utf-8")
    client = (ROOT / "src/client/init.client.luau").read_text(encoding="utf-8")
    init = server["init.server"]
    names = dict(re.findall(r'^\s*(\w+) = "(\w+)"', source, re.M))
    assert names.pop("FOLDER_NAME") == "HauntedAuctionRemotes"
    outbound = {"StateSync", "ToastNotify"}
    inbound = {"PeekVault", "PlaceBid", "NightAction", "TradeAction", "ShopAction", "MonetizeRequest", "SetLanguage"}
    assert len(names) == 9 and set(names.values()) == inbound | outbound
    links = re.findall(r"local (\w+) = makeRemote\(RemoteNames\.(\w+)\)", init)
    assert len(links) == len(names) and {key for _, key in links} == set(names)
    assert set(re.findall(r"waitRemote\(RemoteNames\.(\w+)\)", client)) == set(names)
    handlers = re.findall(r"^(\w+)\.OnServerEvent:Connect\(function\(([^\n]*)\)\n(.*?)^end\)", init, re.M | re.S)
    assert sum(code.count("OnServerEvent") for code in server.values()) == len(handlers) == len(inbound)
    assert {name for name, key in links if names[key] in inbound} == {h[0] for h in handlers}
    channels = set()
    for name, params, body in handlers:
        guard = re.match(r'\s*if not DataProfileService\.isReady\(player\) or not SecurityGuard\.checkRateLimit'
                         r'\(player, "(\w+)", [\d.]+, \d+\) or select\("#", \.\.\.\) (?:~= 0|> 1) then\s+return\s+end', body)
        assert guard and params.endswith("...: unknown"), f"Missing first-line gate: {name}"
        channels.add(guard[1])
    assert len(channels) == len(inbound)
    sec = server["SecurityGuard"]
    for token in ("num == num", "math.abs(num) ~= math.huge", "value >= 0", "value % 1 == 0",
                  "#txt > 0", "math.min(32, maxLen)", 'admit(prefix .. "*", now, 0, 12)'):
        assert token in sec, f"Missing guard: {token}"
    cleanup = init.split("Players.PlayerRemoving:Connect(", 1)[1].split("\nend)", 1)[0]
    for method in ("TradeService.removePlayer", "disconnectPlayer", "LeaderboardService.refreshRoom",
                   "AuctionAndHauntService.onPlayerRemoving", "MonetizationService.cleanupPlayer",
                   "SecurityGuard.cleanupPlayer", "DataProfileService.cleanupPlayer"):
        assert method + "(" in cleanup, f"Missing cleanup: {method}"
    dp = server["DataProfileService"]
    for cost, player in (("cost", "player"), ("giveA", "a"), ("giveB", "b")):
        assert f"{cost} > DataProfileService.availableCoins({player})" in dp, f"Unreserved debit: {cost}"
    auction = server["AuctionAndHauntService"]
    assert "DataProfileService.reserveBid(player, targetBid)" in auction and "releaseBid(previousLeader)" in auction


def check_heartbeat(server: dict[str, str]) -> None:
    """Follow synchronous calls in the project's top-level Luau functions, excluding deferred jobs."""
    functions, aliases, pending = {}, {}, []
    for module, source in server.items():
        source = re.sub(r"--[^\n]*", "", source)
        aliases[module] = dict(re.findall(r'local (\w+) = require\([^\n]*?WaitForChild\("(\w+)"\)', source))
        source = re.sub(r'^([ \t]*)task\.defer\(function\([^\n]*\n.*?^\1end\)', '', source, flags=re.M | re.S)
        for name, body in re.findall(r"^(?:local )?function ([\w.]+)\([^\n]*\n(.*?)^end\b", source, re.M | re.S):
            functions[module, name] = body
        pending.extend((module, "Heartbeat", b) for b in re.findall(
            r"\.Heartbeat:Connect\(function\([^\n]*\n(.*?)^end\)", source, re.M | re.S))
    assert len(pending) == sum(s.count(".Heartbeat:Connect") for s in server.values()) == 1
    visited = set()
    while pending:
        module, name, body = pending.pop()
        if (module, name) in visited:
            continue
        visited.add((module, name))
        io = re.search(r"\b(?:LogEconomyEvent|LogOnboardingFunnelStepEvent|DataStoreService|BadgeService|GetOrderedDataStore|GetDataStore|GetSortedAsync|"
                       r"GetAsync|SetAsync|UpdateAsync|IncrementAsync|RemoveAsync|UserHasBadgeAsync|AwardBadge(?:Async)?)\b", body)
        assert not io, f"Heartbeat synchronous I/O in {module}/{name}: {io[0]}"
        calls = re.findall(r"(?<![\w.:])(\w+(?:\.\w+)?)\s*\(", body)
        calls.extend(re.findall(r"\b(?:x?pcall)\(\s*(\w+(?:\.\w+)?)\s*[,)]", body))
        for call in calls:
            owner, dot, method = call.partition(".")
            target = aliases[module].get(owner, owner) if dot else module
            key = (target, target + "." + method if dot else call)
            if key in functions:
                pending.append((*key, functions[key]))
    for name in ("AuctionAndHauntService.heartbeat", "TradeService.step"):
        assert (name.split(".")[0], name) in visited, f"Missing Heartbeat path: {name}"


def check_progress_and_trade(server: dict[str, str]) -> None:
    config = (ROOT / "src/shared/GameConfig.luau").read_text(encoding="utf-8")
    relics = re.findall(r'nameKey = "(relic_\w+)"', config)
    assert len(set(relics)) == len(relics) == 24
    models = (ROOT / "src/client/RelicModelBuilder.luau").read_text(encoding="utf-8")
    shapes = re.findall(r'if key == "(relic_\w+)" then\s+return \{(.*?)\n\t\t\}', models, re.S)
    assert sorted(key for key, _ in shapes) == sorted(relics), "Missing relic model"
    assert len(set(body for _, body in shapes)) == len(relics), "Duplicate relic geometry"
    assert all(2 <= body.count("size =") <= 5 for _, body in shapes), "Mobile relic part budget"
    assert re.findall(r"required = (\d+), coins = (\d+)", config) == [("4", "300"), ("8", "1000"), ("16", "2500"), ("24", "6000")]
    keys = re.findall(r'key = "(\w+)", badgeId = \d+', config)
    assert len(keys) == 6 and set(keys) == {"first_win", "first_seal", "exorcist_10",
                                            "blood_moon_survivor", "coin_tycoon", "master_collector"}
    badge = server["BadgeAndCodexService"]
    assert re.search(r"badgeId <= 0.*?return.*?task\.defer\(function.*?pcall\(function.*?BadgeService:AwardBadgeAsync", badge, re.S)
    assert re.search(r"not profile\.codexRewards\[key\] then.*?profile\.codexRewards\[key\] = true\s+profile\.coins \+= tier\.coins", badge, re.S)
    assert "BadgeAndCodexService.record(" in server["DataProfileService"]
    trade = server["TradeService"]
    assert "TradeService.loadPolicy(player)" in server["init.server"]
    assert "PolicyService:GetPolicyInfoForPlayerAsync(player)" in trade
    assert "policy.IsPaidItemTradingAllowed" in trade and "tradingAllowed[player] = nil" in trade
    assert "not tradingAllowed[player] or not tradingAllowed[target]" in trade
    assert "not tradingAllowed[s.a] or not tradingAllowed[s.b]" in trade
    for token in ("if Auction.isTradeOpen() then", "if not Auction.isTradeOpen() then", "not check(s, now)",
                  "revision ~= s.revision", "now + 3, 3", "now < readyAt", "left.confirmed and right.confirmed",
                  "GameConfig.MAX_RELICS_PER_PLAYER", "Auction.commitTrade("):
        assert token in trade, f"Missing Trade check: {token}"
    auction = server["AuctionAndHauntService"]
    assert re.search(r'isTradeOpen\(\): boolean\s+return phase ~= "NIGHT_HAUNT"', auction)
    assert "if not AuctionAndHauntService.isTradeOpen() or not DataProfileService.commitTradeBalances(" in auction


def check_translations(loc: str) -> set[str]:
    """Compare EN/VI format arguments before a missing value reaches string.format."""
    entries = re.findall(r"^\t(\w+)\s*=\s*\{([^{}]*)\},", loc, re.M)
    names = {key for key, _ in entries}
    assert len(entries) == len(names) == len(re.findall(r"^\t\w+\s*=\s*\{", loc, re.M)), \
        "Duplicate or malformed localization entry"
    for key, body in entries:
        fields = re.findall(r'\b(en|vi)\s*=\s*"((?:[^"\\]|\\.)*)"', body)
        values = dict(fields)
        assert len(fields) == 2 and set(values) == {"en", "vi"} and all(s.strip() for s in values.values()), \
            f"Missing EN/VI text: {key}"
        args = [re.findall(r"%(?:\.\d+)?[sdf]", values[lang].replace("%%", "")) for lang in ("en", "vi")]
        assert args[0] == args[1], f"EN/VI arguments differ: {key} {args}"
    config = (ROOT / "src/shared/GameConfig.luau").read_text(encoding="utf-8")
    bot_keys = set(re.findall(r'\b(?:bidKey|foldKey|counterKey|returnKey)\s*=\s*"(\w+)"', config))
    assert bot_keys <= names, f"Missing bot dialogue: {bot_keys - names}"
    return names


def check_live_ids(config: str, game: str) -> list[str]:
    """Allow disabled slots in a development build. Never count them as configured for LIVE."""
    assert re.findall(r"^\s*DEV_FREE_TEST_IN_STUDIO\s*=\s*(\w+)\s*,", config, re.M) == ["false"], \
        "Set DEV_FREE_TEST_IN_STUDIO = false before publish"
    assert "DEV_FREE_TEST_IN_STUDIO == true and RunService:IsStudio()" in config
    missing: list[str] = []
    assets: set[int] = set()
    badges: set[int] = set()
    for section, expected in (("GAMEPASSES", {"vip_collector", "double_coins", "auto_uv"}),
                              ("DEV_PRODUCTS", {"coin_pack_s", "coin_pack_l", "instant_purify"})):
        block = config.split(section + " = {", 1)[1].split("\n\t},", 1)[0]
        rows = re.findall(r'^\s*(\w+)\s*=\s*\{\s*key = "(\w+)",\s*assetId = (\d+),', block, re.M)
        assert len(rows) == block.count("assetId") == 3 and {k for k, _, _ in rows} == expected, section
        for key, name, raw in rows:
            value = int(raw)
            assert key == name and value < 2**53 and value not in assets, f"Invalid or duplicate assetId: {key}"
            if value:
                assets.add(value)
            else:
                missing.append(key)
    rows = re.findall(r'^\s*\{ key = "(\w+)", badgeId = (\d+) \},', game, re.M)
    assert len(rows) == 6, "Expected six badge IDs"
    for key, raw in rows:
        value = int(raw)
        assert value < 2**53 and value not in badges, f"Invalid or duplicate badgeId: {key}"
        if value:
            badges.add(value)
        else:
            missing.append(key)
    return missing


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--live", "--release", dest="live", action="store_true", help="Require all six asset IDs and six badge IDs")
    args = parser.parse_args()
    if not __debug__:
        raise RuntimeError("Run without -O so validation assertions are enabled")
    missing = [f for f in REQUIRED_FILES if not (ROOT / f).exists()]
    assert not missing, f"Missing files: {missing}"
    prompts = (ROOT / "MASTER_PROMPTS_5_PHA_ANTI_IDE.md").read_text(encoding="utf-8")
    for p in ("Prompt 0.1", "Prompt 0.2", "Prompt 1.1", "Prompt 1.2", "Prompt 2.1", "Prompt 2.2", "Prompt 3.1", "Prompt 3.2", "Prompt 4.1", "Prompt 4.2", "Prompt 5.1", "Prompt 5.2"):
        assert p in prompts, f"Missing {p}"
    print(f"[PASS] 1/12 Structure ({len(REQUIRED_FILES)} files) & 12 Master Prompts")

    forbidden = [r"(?<!task\.)\bwait\s*\(", r"(?<!task\.)\bspawn\s*\(", r"(?<!task\.)\bdelay\s*\(", r"\bBodyVelocity\b", r"\bBodyGyro\b", r"\bany\b"]
    files = list((ROOT / "src").rglob("*.luau")) + [ROOT / "STUDIO_COMMAND_BAR_BUILD_MAP.luau"]
    files.extend((ROOT / "tools/tests").rglob("*.luau"))
    for f in files:
        txt = f.read_text(encoding="utf-8")
        assert txt.startswith("--!strict"), f"{f.name} missing --!strict"
        for pat in forbidden:
            for ln, line in enumerate(txt.splitlines(), 1):
                assert not re.search(pat, line.split("--")[0]), f"{f.name}:{ln} forbidden {pat}"
    print(f"[PASS] 2/12 Strict Luau rules across {len(files)} files")

    expected: dict[str, str] = {}
    for p in (ROOT / "src" / "shared").glob("*.luau"):
        expected[f"ModuleScript:{p.stem}"] = p.read_text(encoding="utf-8")
    for p in (ROOT / "src" / "server").glob("*.luau"):
        expected["Script:Server" if p.name == "init.server.luau" else f"ModuleScript:{p.stem}"] = p.read_text(encoding="utf-8")
    for p in (ROOT / "src" / "client").glob("*.luau"):
        expected["LocalScript:Client" if p.name == "init.client.luau" else f"ModuleScript:{p.stem}"] = p.read_text(encoding="utf-8")
    assert len(expected) == len(list((ROOT / "src").rglob("*.luau"))), "Unmapped or duplicate Luau module"
    check_artifacts()
    for lbl in (f"{PROJECT_NAME}_MVP.rbxlx", f"{PROJECT_NAME}_Package.rbxmx"):
        assert extract_scripts(ROOT / lbl) == expected, f"3-layer mismatch in {lbl}"
    assert json.loads((ROOT / "sourcemap.json").read_text(encoding="utf-8"))["name"] == PROJECT_NAME
    print(f"[PASS] 3/12 3-layer byte-for-byte sync ({len(expected)} scripts)")

    # 4/12 Map 3-way & SpawnLocation Neutral=true
    tree = ET.parse(ROOT / f"{PROJECT_NAME}_MVP.rbxlx")
    check_map(tree)
    spawns = [it for it in tree.getroot().iter("Item") if it.attrib.get("class") == "SpawnLocation"]
    assert len(spawns) >= 1
    for sp in spawns:
        nt = sp.find("Properties/bool[@name='Neutral']")
        assert nt is not None and nt.text == "true", "SpawnLocation must have Neutral=true"
    print("[PASS] 4/12 3-way map & SpawnLocation Neutral=true verified")

    # 5/12 DataStore full load
    dp = (ROOT / "src/server/DataProfileService.luau").read_text(encoding="utf-8")
    for field in ("tbl.upgrades", "tbl.redeemedCodes", "tbl.lastDailyDay", "tbl.dailyQuestProgress",
                  "tbl.codexUnlocked", "tbl.achievements", "tbl.codexRewards", "tbl.processedReceipts",
                  "tbl.receiptOrder", "tbl.onboardingCompleted", "tbl.onboardingStep",
                  "tbl.savedGallery", "tbl.rebirths", "tbl.museumTrophies", "tbl.unlockedSkins",
                  "tbl.equippedSkin", "tbl.weeklyQuestProgress", "tbl.seasonPurified",
                  "tbl.starterRelicGranted", "entry.curseLevel"):
        assert field in dp, f"DataProfileService missing load for {field}"
    print("[PASS] 5/12 Full DataStore restore verified")

    # 6/12 Security & LIVE Monetization
    sec = (ROOT / "src/server/SecurityGuard.luau").read_text(encoding="utf-8")
    mon = (ROOT / "src/server/MonetizationService.luau").read_text(encoding="utf-8")
    assert "checkRateLimit" in sec and "cleanupPlayer" in sec
    assert "PromptGamePassPurchaseFinished" in mon and "ProcessReceipt" in mon and "assetId <= 0" in mon
    missing_ids = check_live_ids((ROOT / "src/shared/MonetizationConfig.luau").read_text(encoding="utf-8"),
                                 (ROOT / "src/shared/GameConfig.luau").read_text(encoding="utf-8"))
    if missing_ids:
        message = f"LIVE blocked, {len(missing_ids)} IDs unset: " + ", ".join(missing_ids)
        if args.live:
            raise SystemExit("[FAIL] " + message)
        print("[WARN] " + message)
    assert "DataProfileService.processReceipt(" in mon and "current.processedReceipts[purchase.id]" in dp
    assert "checkArchive(session, request.id)" in dp and "archive:SetAsync(oldest, true)" in dp
    telemetry = (ROOT / "src/server/TelemetryService.luau").read_text(encoding="utf-8")
    for token in ("LogOnboardingFunnelStepEvent", "LogEconomyEvent", "pcall", "RunService:IsStudio()"):
        assert token in telemetry, f"Missing telemetry path: {token}"
    assert "profile.funnel = readFlags(tbl.funnel)" in dp
    print("[PASS] 6/12 Security, receipt, telemetry & monetization guards")

    # 7/12 Localization & HUD A11y
    loc = (ROOT / "src/shared/Localization.luau").read_text(encoding="utf-8")
    defined = check_translations(loc)
    used = set()
    for f in (ROOT / "src").rglob("*.luau"):
        used.update(re.findall(r'Localization\.t\([^,]+,\s*"([^"]+)"\)', f.read_text(encoding="utf-8")))
    assert not (used - defined), f"Missing localization keys: {used - defined}"
    hud = (ROOT / "src/client/HudController.luau").read_text(encoding="utf-8")
    assert "helpModal" in hud and "addTextLimit" in hud
    assert "MarketplaceService:GetProductInfoAsync(" in hud and "spec.priceRobux" not in hud
    assert "Enum.InfoType.GamePass" in hud and "Enum.InfoType.Product" in hud
    print(f"[PASS] 7/12 EN/VI keys & format arguments ({len(defined)} pairs), Help Modal & TextSizeConstraints")

    # 8/12 Gameplay invariants
    svc = (ROOT / "src/server/AuctionAndHauntService.luau").read_text(encoding="utf-8")
    assert 'phase ~= "NIGHT_HAUNT"' in svc and "lastSignature" in hud and '"sanity_broken"' in svc and "SANITY BROKEN" in loc
    print("[PASS] 8/12 Gameplay invariants (phase guard, sanity shatter, click-safe HUD)")

    env = _env()
    selene = shutil.which("selene", path=env["PATH"])
    assert selene, "Missing Selene"
    assert "0.27.1" in subprocess.check_output([selene, "--version"], cwd=ROOT, env=env, text=True)
    r = subprocess.run([selene, "src", "tools/tests", "STUDIO_COMMAND_BAR_BUILD_MAP.luau"],
                       cwd=ROOT, env=env, capture_output=True, text=True, encoding="utf-8")
    assert r.returncode == 0 and re.search(r"\b0 warnings\b", r.stdout + r.stderr), f"Selene failed:\n{r.stdout}\n{r.stderr}"
    print("[PASS] 9/12 Selene 0.27.1 (0 errors, 0 warnings)")

    rojo = shutil.which("rojo", path=env["PATH"])
    assert rojo, "Missing Rojo"
    assert "7.4.4" in subprocess.check_output([rojo, "--version"], cwd=ROOT, env=env, text=True)
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "check.rbxl"
        r = subprocess.run([rojo, "build", "default.project.json", "-o", str(out)],
                           cwd=ROOT, env=env, capture_output=True, text=True, encoding="utf-8")
        assert r.returncode == 0 and out.is_file() and out.stat().st_size > 0, f"Rojo failed:\n{r.stdout}\n{r.stderr}"
    print("[PASS] 10/12 Rojo 7.4.4 build verified")

    server = {p.stem: p.read_text(encoding="utf-8") for p in (ROOT / "src/server").rglob("*.luau")}
    check_remotes(server)
    print("[PASS] 11/12 Remote registration, rate limits, reserved funds & cleanup")
    check_progress_and_trade(server)
    check_heartbeat(server)
    print("[PASS] 12/12 Codex, Trade phase & confirmation guards, Heartbeat I/O paths")

    luau = os.environ.get("LUAU_CLI") or shutil.which("luau")
    if luau:
        subprocess.run([sys.executable, "tools/test_remote_guards.py", "--luau", luau], cwd=ROOT, check=True)
    else:
        print("[INFO] Offline fuzz not run. Set LUAU_CLI or run tools/test_remote_guards.py --luau <path>")

    lsp = env.get("LUAU_LSP_BIN")
    if not (lsp and Path(lsp).exists()):
        lsp = shutil.which("luau-lsp", path=env["PATH"])
    defs = env.get("LUAU_DEFS")
    if lsp and defs and Path(defs).exists():
        r = subprocess.run([lsp, "analyze", "--platform=roblox", f"--definitions={defs}", "--sourcemap=sourcemap.json", "src"],
                           cwd=ROOT, env=env, capture_output=True, text=True, encoding="utf-8")
        out = (r.stdout or "") + (r.stderr or "")
        errs = [ln for ln in out.splitlines() if re.search(r"TypeError|SyntaxError|DeprecatedApi|UnknownGlobal|Sourcemap parsing failed", ln)]
        assert not errs, "luau-lsp errors:\n" + "\n".join(errs[:40])
        print("[PASS] Extra: luau-lsp strict type check (0 errors, sourcemap synced)")
    else:
        print("[INFO] luau-lsp skipped (set LUAU_LSP_BIN & LUAU_DEFS)")

    lune = env.get("LUNE_BIN")
    if not (lune and Path(lune).exists()):
        lune = shutil.which("lune", path=env["PATH"])
    if lune and (ROOT / "tests/run.luau").exists():
        r = subprocess.run([lune, "run", "tests/run.luau"], cwd=ROOT, env=env, capture_output=True, text=True, encoding="utf-8")
        assert r.returncode == 0, f"Lune layout tests failed:\n{r.stdout}\n{r.stderr}"
        print(f"[PASS] Extra: {(r.stdout or '').strip()}")
    else:
        print("[INFO] lune skipped (set LUNE_BIN)")

    print(f"=== ALL 12/12 CHECKS PASSED: {PROJECT_NAME} ===")


if __name__ == "__main__":
    main()
