#!/usr/bin/env python3
"""Replay the supplied rare factory in isolated native processes without changing its force."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import statistics
import subprocess
import tarfile
import tempfile

ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("save", type=Path)
    parser.add_argument("--mods", required=True, type=Path)
    parser.add_argument("--reference", help="Git revision to compare with the current sources")
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    executable = os.environ["FACTORIO"]
    digest = hashlib.sha256(args.save.read_bytes()).hexdigest()
    args.output.mkdir(parents=True, exist_ok=True)
    measurements = []
    statuses = []
    with tempfile.TemporaryDirectory(prefix="fp-saved-rare-") as temporary:
        workspace = Path(temporary)
        mods = workspace / "mods"
        mods.mkdir()
        for source in args.mods.glob("*.zip"):
            if not source.name.startswith("factoryplanner_"):
                (mods / source.name).symlink_to(source.resolve())
        settings = json.loads((args.mods / "mod-list.json").read_text())
        settings["mods"] = [m for m in settings["mods"] if m["name"] != "factoryplanner-test"]
        settings["mods"].append({"name": "factoryplanner-test", "enabled": True})
        (mods / "mod-list.json").write_text(json.dumps(settings))
        if (args.mods / "mod-settings.dat").exists():
            shutil.copyfile(args.mods / "mod-settings.dat", mods / "mod-settings.dat")
        if args.reference:
            archive = workspace / "source.tar"
            subprocess.run(["git", "archive", "--format=tar", f"--output={archive}",
                            args.reference, "modfiles"], cwd=ROOT, check=True)
            with tarfile.open(archive) as sources:
                sources.extractall(mods, filter="data")
            (mods / "modfiles").rename(mods / "factoryplanner")
        else:
            shutil.copytree(ROOT / "modfiles", mods / "factoryplanner")
        tester = mods / "factoryplanner-test"
        tester.mkdir()
        (tester / "info.json").write_text(json.dumps({"name": "factoryplanner-test", "version": "2.1.0",
            "title": "Saved rare factory validation", "author": "test", "factorio_version": "2.1",
            "dependencies": ["factoryplanner"]}))
        (tester / "options.lua").write_text(f"return {{reference={str(bool(args.reference)).lower()}}}\n")
        shutil.copyfile(ROOT / "tests/validation/rare-factory-save.lua", tester / "runner.lua")
        for repetition in range(1, 4):
            config = workspace / f"config-{repetition}.ini"
            config.write_text(f"[path]\nread-data=__PATH__system-read-data__\n"
                              f"write-data={workspace}/data-{repetition}\n[general]\nlocale=en\n")
            logfile = args.output / f"run-{repetition}.log"
            with logfile.open("w") as output:
                result = subprocess.run([executable, "-c", str(config), "--mod-directory", str(mods),
                    "--disable-audio", "--benchmark", str(args.save.resolve()), "--benchmark-ticks", "1"],
                    stdout=output, stderr=subprocess.STDOUT, timeout=180)
            content = logfile.read_text()
            matches = re.findall(r"FP_SAVED_METRIC (\d+) (\S+) .*?([\d.]+)\s*ms", content)
            if result.returncode or "FP_SAVED_PASS" not in content or [int(sample) for sample, _, _ in matches] != [1, 2, 3]:
                raise RuntimeError(f"Saved factory validation failed: {logfile}")
            statuses.extend(status for _, status, _ in matches)
            measurements.extend(float(value) for _, _, value in matches)
            print(f"Processus {repetition}/3 : trois recalculs mesurés et journal vérifié.", flush=True)
    assert hashlib.sha256(args.save.read_bytes()).hexdigest() == digest
    report = args.output / "report.md"
    report.write_text("# Recalcul de la sauvegarde fournie\n\n"
        "Méthode : trois processus Factorio indépendants, trois recalculs par processus, soit neuf observations. "
        "Le chargement et sa migration précèdent les mesures. Chaque recalcul efface le cache Simplex. "
        "Les durées proviennent de LuaProfiler autour de `solver.update`, sans utiliser les durées des outils. "
        "Les mods et leurs réglages locaux sont repris ; les recherches, qualités et bonus de la sauvegarde restent inchangés.\n\n"
        f"- Sources : {args.reference or 'copie de travail'}.\n"
        f"- Médiane : {statistics.median(measurements):.3f} ms.\n"
        f"- Minimum / maximum : {min(measurements):.3f} / {max(measurements):.3f} ms.\n"
        f"- Calculs réussis : {statuses.count('nil')} / 9.\n"
        f"- SHA-256 de la sauvegarde, identique avant et après : `{digest}`.\n\n"
        "La variante corrigée vérifie chaque étage, les quatre objectifs et les nombres de machines. "
        "La référence conserve les échecs pour comparaison. Ces mesures portent sur ce plan et cette machine ; "
        "elles ne mesurent ni le rendu graphique ni la latence des clics.\n")
    print(f"Rapport : {report}")


if __name__ == "__main__":
    main()
