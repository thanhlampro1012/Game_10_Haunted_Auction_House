#!/usr/bin/env python3
"""Run production server handlers with isolated Luau CLI doubles. No Roblox connection."""
from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "src"
TEST = ROOT / "tools/tests/remote_guard.luau"
MODULES = {
    "shared": ("GameTypes", "GameConfig", "RemoteNames", "Localization", "MonetizationConfig"),
    "server": ("SecurityGuard", "TelemetryService", "BadgeAndCodexService", "TradeJournal", "DataProfileService", "MonetizationService",
               "LeaderboardService", "AuctionAndHauntService", "TradeService"),
}

# Only the temporary test bundle can inspect module-private state.
PROBES = {
    "SecurityGuard": "lastEventAt,windowLog",
    "TelemetryService": "income",
    "DataProfileService": "sessions,dirtyFlags",
    "MonetizationService": "ownedPassCache",
    "TradeService": "sessions,inviteAfter,tradingAllowed",
    "AuctionAndHauntService": "playerRelics,playerSanity,playerGallerySlot,playerLang,introThrough,bloodMoonSurvivors,vaults",
    "LeaderboardService": "names,boards",
}


def bundle() -> str:
    chunks = []
    for folder, names in MODULES.items():
        for name in names:
            code = (SOURCE / folder / f"{name}.luau").read_text(encoding="utf-8")
            if name == "DataProfileService":
                chunks.append("inspect.newProfiles = function()\n" + code + "\nend")
            if name in PROBES:
                marker = f"return {name}"
                head, sep, tail = code.rpartition(marker)
                if not sep or tail.strip():
                    raise ValueError(f"Missing return in {name}")
                fields = ", ".join(f"{k} = {k}" for k in PROBES[name].split(","))
                code = head + f"inspect.{name} = function() return {{{fields}}} end\n" + marker
            chunks.append(f"modules.{name} = (function()\n{code}\nend)()")
    server = (SOURCE / "server/init.server.luau").read_text(encoding="utf-8")
    chunks.append("do\n" + server + "\ninspect.connections = playerConnections\nend")
    test = TEST.read_text(encoding="utf-8")
    return test.replace("-- INSERT SERVER HERE", "\n".join(chunks))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--luau", default=os.environ.get("LUAU_CLI") or shutil.which("luau"))
    args = parser.parse_args()
    if not args.luau:
        parser.error("Supply --luau <path to Luau CLI> or set LUAU_CLI")
    with tempfile.TemporaryDirectory() as tmp:
        script = Path(tmp) / "guards.luau"
        script.write_text(bundle(), encoding="utf-8")
        result = subprocess.run([args.luau, str(script)], cwd=tmp, capture_output=True,
                                text=True, encoding="utf-8", timeout=45)
    print(result.stdout, end="")
    if result.returncode or "ALL REMOTE TESTS PASSED" not in result.stdout:
        raise SystemExit("[FAIL] " + result.stderr)


if __name__ == "__main__":
    main()
