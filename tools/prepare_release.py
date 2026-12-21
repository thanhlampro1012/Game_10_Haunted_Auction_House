"""Build a separate, locally verified Roblox package. Never publish or edit the working source."""
import argparse
import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from verify_project import PROJECT_NAME, REQUIRED_FILES, ROOT, check_live_ids


def unique_keys(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"Duplicate key: {key}")
        result[key] = value
    return result


def read_ids(path: Path) -> dict:
    template = json.loads((ROOT / "release/ids.example.json").read_text(encoding="utf-8"))
    ids = json.loads(path.read_text(encoding="utf-8-sig"), object_pairs_hook=unique_keys)
    if not isinstance(ids, dict) or ids.keys() != template.keys():
        raise ValueError("Expected GAMEPASSES, DEV_PRODUCTS and ACHIEVEMENTS")
    seen = set()
    for group, expected in template.items():
        entries = ids[group]
        if not isinstance(entries, dict) or entries.keys() != expected.keys():
            raise ValueError(f"Expected {group} keys: {', '.join(expected)}")
        for key, value in entries.items():
            if type(value) is not int or not 0 < value < 2**53:
                raise ValueError(f"{key} must be a positive, exact integer ID")
            namespace = "badge" if group == "ACHIEVEMENTS" else "asset"
            if (namespace, value) in seen:
                raise ValueError(f"Duplicate {namespace} ID for {key}")
            seen.add((namespace, value))
    return ids


def configure(stage: Path, ids: dict) -> None:
    shared = stage / "src/shared"
    for name, field, entries in (
        ("MonetizationConfig", "assetId", {**ids["GAMEPASSES"], **ids["DEV_PRODUCTS"]}),
        ("GameConfig", "badgeId", ids["ACHIEVEMENTS"]),
    ):
        path = shared / f"{name}.luau"
        text = path.read_text(encoding="utf-8")
        for key, value in entries.items():
            pattern = rf'(key = "{re.escape(key)}", {field} = )[0-9]+'
            text, count = re.subn(pattern, lambda m: m[1] + str(value), text)
            if count != 1:
                raise ValueError(f"Expected exactly one slot for {key}")
        path.write_bytes(text.encode("utf-8"))
    if check_live_ids((shared / "MonetizationConfig.luau").read_text(encoding="utf-8"),
                      (shared / "GameConfig.luau").read_text(encoding="utf-8")):
        raise ValueError("Missing IDs")


def build(target: str, ids: dict, destination: Path) -> Path:
    destination.mkdir(exist_ok=True, parents=True)
    output = destination / target
    if output.exists():
        raise ValueError(f"{output} already exists. Rename the previous build before building again.")
    with tempfile.TemporaryDirectory(dir=destination) as tmp:
        stage = Path(tmp)
        for name in REQUIRED_FILES:
            if name.startswith("src/") or name.endswith((".rbxlx", ".rbxmx")) or name == "sourcemap.json":
                continue
            (stage / name).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / name, stage / name)
        shutil.copytree(ROOT / "src", stage / "src")
        configure(stage, ids)
        subprocess.run([sys.executable, "tools/build_roblox_artifacts.py"], cwd=stage, check=True)
        subprocess.run([sys.executable, "tools/verify_project.py", "--live"], cwd=stage, check=True)
        bundle = stage / "verified"
        bundle.mkdir()
        for suffix in ("MVP.rbxlx", "Package.rbxmx"):
            shutil.copyfile(stage / f"{PROJECT_NAME}_{suffix}", bundle / f"{PROJECT_NAME}_{target}_{suffix}")
        (bundle / "ids.json").write_text(json.dumps(ids, indent=2) + "\n", encoding="utf-8")
        bundle.rename(output)
    return output


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target", choices=("test", "production"))
    args = parser.parse_args()
    if not __debug__:
        parser.error("Run without -O")
    path = ROOT / f"release/ids.{args.target}.json"
    try:
        ids = read_ids(path)
        output = build(args.target, ids, ROOT / "dist")
    except (ValueError, OSError, subprocess.CalledProcessError) as exc:
        parser.error(str(exc))
    print(f"[OK] Local build only: {output}. Confirm IDs and experience ownership on Roblox.")


if __name__ == "__main__":
    main()
