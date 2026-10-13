#!/usr/bin/env python3
"""Validate final technology costs with an isolated, locally available pYanodon modset."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[2]
MOD_NAMES = {"pycoalprocessing", "pyfusionenergy", "pyindustry", "pyrawores",
             "pypetroleumhandling", "pyalienlife", "pyhightech", "pyalternativeenergy", "pypostprocessing"}


def main():
    import argparse
    parser = argparse.ArgumentParser()
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--mods", type=Path)
    group.add_argument("--cost-cache", type=Path)
    parser.add_argument("--cache-decoder", type=Path)
    args = parser.parse_args()
    selected = {}
    for source in args.mods.glob("py*.zip") if args.mods else ():
        with zipfile.ZipFile(source) as archive:
            info = json.loads(archive.read(next(name for name in archive.namelist()
                                               if name.count("/") == 1 and name.endswith("/info.json"))))
        name = info["name"]
        if name not in MOD_NAMES and not re.fullmatch(r"py[a-z]+graphics[0-9]*", name):
            continue
        version = tuple(int(part) for part in info["version"].split("."))
        if name not in selected or version > selected[name][0]:
            selected[name] = version, source
    missing = MOD_NAMES - selected.keys()
    if args.mods and missing:
        raise RuntimeError("Missing local pYanodon mods: " + ", ".join(sorted(missing)))
    with tempfile.TemporaryDirectory(prefix="fp-technology-catalog-", dir="/private/tmp") as temporary:
        workspace = Path(temporary)
        mods = workspace / "mods"
        mods.mkdir()
        shutil.copytree(ROOT / "modfiles", mods / "factoryplanner")
        for name, (_, source) in selected.items():
            (mods / source.name).symlink_to(source)
        tester = mods / "factoryplanner-test"
        tester.mkdir()
        (tester / "info.json").write_text(json.dumps({"name":"factoryplanner-test", "version":"2.1.0",
            "title":"Technology catalogue validation", "author":"test", "factorio_version":"2.1",
            "dependencies":["factoryplanner"]}))
        shutil.copyfile(ROOT / "tests/validation/technology-catalog.lua", tester / "runner.lua")
        if args.cost_cache:
            (tester / "cost-cache.lua").write_text(args.cost_cache.read_text(encoding="utf-8-sig"))
            shutil.copyfile(ROOT / "tests/validation/technology-cost-data.lua", tester / "data.lua")
            if args.cache_decoder:
                shutil.copyfile(args.cache_decoder, tester / "cache-decoder.lua")
        enabled = {"base", "factoryplanner", "factoryplanner-test"} | selected.keys()
        (mods / "mod-list.json").write_text(json.dumps({"mods":[{"name":name,"enabled":name in enabled}
            for name in sorted(enabled | {"space-age", "quality", "recycler", "elevated-rails"})]}))
        environment = dict(os.environ, FACTORIO_USERDATA="/private/tmp/fp-quality-no-user-config")
        environment.pop("FACTORIO_GUI_LAUNCH", None)
        run = subprocess.run(["bash", str(ROOT / "tests/factorio.sh"), "--mod-directory", str(mods),
            "--benchmark", str(ROOT / "tests/test.zip"), "--benchmark-ticks", "1"],
            cwd=ROOT, env=environment, capture_output=True, text=True, timeout=180)
        log = run.stdout + run.stderr
        directory = ROOT / ".git/quality-validation"
        directory.mkdir(exist_ok=True)
        stem = "technology-cost-cache" if args.cost_cache else "technology-catalog"
        (directory / f"{stem}.log").write_text(log)
        match = re.search(r"FP_TECHNOLOGY_CATALOG_PASS (\d+) (\d+) (\d+)", log)
        if run.returncode or not match or (args.cost_cache and int(match[3]) == 0):
            raise RuntimeError("Catalogue validation failed: " + "\n".join(log.splitlines()[-20:]))
        report = ["# Catalogue technologique pYanodon", "",
            (f"Source : `{args.cost_cache}`. Les couts du cache sont chargés comme technologies de test "
             "dans Factorio 2.1. Les autres composants du modset pYanodon ne sont pas chargés. "
             "Les nombres d’unités absents du cache reçoivent une valeur de test ; seuls les packs, "
             "leurs ratios et les durées sont comparés." if args.cost_cache else "Modset réel chargé."), "",
            "Méthode : chargement natif des données indiquées, parcours exhaustif des technologies "
            "visibles à unités de science, comparaison des durées, des quantités normalisées et de l’identité des sorties. "
            "Chaque technologie est comptée une seule fois. Aucun chiffre de performance n’est mesuré.", "",
            f"Technologies examinées : **{match[1]}** ; recettes utilisables vérifiées : **{match[2]}**. "
            f"Dont **{match[3]}** technologies distinctes importées du cache (cout unitaire complet disponible).", "",
            "Le parcours valide les prototypes finaux et le catalogue du planificateur ; il ne simule pas une partie complète.", ""]
        report.extend(f"- {name} {'.'.join(map(str, version))}" for name,(version,_) in sorted(selected.items()))
        (directory / f"{stem}.md").write_text("\n".join(report) + "\n")
        print(f"Catalogue validé ; rapport : {directory / f'{stem}.md'}")


if __name__ == "__main__":
    main()
