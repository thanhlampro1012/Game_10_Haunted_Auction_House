"""Exercise the release builder offline. Example IDs must stay in the temporary directory."""
import json
import tempfile
from pathlib import Path

from prepare_release import ROOT, build, read_ids, unique_keys
from verify_project import extract_scripts


def main() -> None:
    if not __debug__:
        raise RuntimeError("Run without -O")
    template = ROOT / "release/ids.example.json"
    json.loads((ROOT / ".vscode/tasks.json").read_text(encoding="utf-8"), object_pairs_hook=unique_keys)
    ids = json.loads(template.read_text(encoding="utf-8"))
    sequence = iter(range(910001, 910013))
    for group in ids.values():
        for key in group:
            group[key] = next(sequence)
    with tempfile.TemporaryDirectory() as folder:
        tmp = Path(folder)
        path = tmp / "ids.json"
        fixture = json.dumps(ids)
        invalid = ["0", "-1", "1.2", "true", "null", '"7"', "9007199254740992", "910004"]
        cases = [fixture.replace("910001", value) for value in invalid]
        cases.extend([fixture.replace("auto_uv", "wrong_key"), fixture.replace("auto_uv", "double_coins"),
                      fixture.replace("910007", "910008"), template.read_text(encoding="utf-8")])
        for case in cases:
            path.write_text(case, encoding="utf-8")
            try:
                read_ids(path)
            except ValueError:
                continue
            raise AssertionError("Invalid ID configuration accepted")
        print(f"[PASS] {len(cases)} invalid release configurations rejected")
        path.write_text(fixture, encoding="utf-8")
        assert read_ids(path) == ids
        for target, data in (("test", fixture), ("production", fixture.replace("9100", "9200"))):
            path.write_text(data, encoding="utf-8")
            intended = read_ids(path)
            output = build(target, intended, tmp)
            assert json.loads((output / "ids.json").read_text()) == intended
            for suffix in ("rbxlx", "rbxmx"):
                scripts = extract_scripts(next(output.glob(f"*_{target}_*.{suffix}")))
                for group, entries in intended.items():
                    config = "GameConfig" if group == "ACHIEVEMENTS" else "MonetizationConfig"
                    field = "badgeId" if group == "ACHIEVEMENTS" else "assetId"
                    for key, value in entries.items():
                        assert f'key = "{key}", {field} = {value}' in scripts[f"ModuleScript:{config}"]
            print(f"[PASS] Both isolated {target} artifacts contain all 12 expected IDs")
        assert json.loads((tmp / "test/ids.json").read_text()) == ids


if __name__ == "__main__":
    main()
