#!/usr/bin/env python3
"""Validate real saves in isolated local Factorio servers."""

import json
import argparse
import os
import re
from pathlib import Path
import shutil
import subprocess
import tarfile
import tempfile
import time
import zipfile

ROOT = Path(__file__).resolve().parents[2]
REFERENCE = "537e38231cd9521973dca4a319e4b355658f59e7"
WRAPPER = ROOT / "tests/factorio.sh"


def run_server(mods, source, destination, phase, log_path, settings):
    command = ["bash", str(WRAPPER), "--mod-directory", str(mods), "--start-server", str(source),
               "--bind", "127.0.0.1:34198", "--server-settings", str(settings)]
    with log_path.open("w") as output:
        process = subprocess.Popen(command, cwd=ROOT, stdin=subprocess.PIPE, stdout=output,
                                   stderr=subprocess.STDOUT, text=True)
        deadline = time.monotonic() + 45
        complete = False
        try:
            while process.poll() is None and time.monotonic() < deadline:
                log = log_path.read_text()
                if "FP_H_PERSISTENCE_FAILED" in log or "Error while running event" in log:
                    break
                if f"FP_H_PERSISTENCE_PASS {phase}" in log and destination.exists():
                    try:
                        with zipfile.ZipFile(destination) as saved:
                            complete = saved.testzip() is None
                    except (OSError, zipfile.BadZipFile):
                        pass
                    if complete:
                        break
                time.sleep(0.1)
            if process.poll() is None:
                process.stdin.write("/quit\n")
                process.stdin.flush()
                try:
                    process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    process.terminate()
                    process.wait(timeout=10)
        finally:
            if process.poll() is None:
                process.terminate()
                process.wait(timeout=10)
        log = log_path.read_text()
        if not complete or process.returncode != 0 or any(text in log for text in (
                "Error while running event", "non-recoverable error", "FP_H_PERSISTENCE_FAILED")):
            raise RuntimeError(f"Persistence phase {phase} failed. Journal: {log_path}\n" + "\n".join(log.splitlines()[-20:]))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--previous-quality-save", type=Path,
                        help="Reload a saved quality phase from an earlier development version.")
    parser.add_argument("--archive", type=Path, help="Validate the final packaged mod instead of the source directory.")
    args = parser.parse_args()
    previous_save = args.previous_quality_save
    if not os.environ.get("FACTORIO"):
        raise RuntimeError("Set FACTORIO to the existing executable; this check never downloads the game.")
    os.environ.setdefault("FACTORIO_USERDATA", "/private/tmp/fp-quality-no-user-config")
    os.environ.pop("FACTORIO_GUI_LAUNCH", None)
    instance = Path(subprocess.check_output(["bash", str(WRAPPER), "--instance"], cwd=ROOT, text=True).strip())
    with tempfile.TemporaryDirectory(prefix="fp-quality-persistence-", dir="/private/tmp") as temporary:
        workspace = Path(temporary)
        run_id = workspace.name
        evidence = instance.parent.parent / "quality-validation" / run_id
        evidence.mkdir(parents=True)
        settings = workspace / "server-settings.json"
        executable = Path(os.environ["FACTORIO"]).resolve()
        example = next(path for path in (executable.parent.parent / "data/server-settings.example.json",
            executable.parent.parent.parent / "data/server-settings.example.json") if path.exists())
        configuration = json.loads(re.sub(r"(?m)^\s*//.*$", "", example.read_text()))
        configuration.update({"name": "Factory Planner validation", "description": "Isolated local save validation",
            "visibility": {"public": False, "lan": False}, "require_user_verification": False,
            "auto_pause": False, "autosave_interval": 0})
        settings.write_text(json.dumps(configuration))
        source = workspace / "initial.zip"
        shutil.copyfile(previous_save or ROOT / "tests/test.zip", source)
        phases = ("reloaded",) if previous_save else ("legacy", "quality", "reloaded", "removed")
        for phase in phases:
            mods = workspace / phase / "mods"
            mods.mkdir(parents=True)
            if phase == "legacy":
                archive = workspace / "reference.tar"
                subprocess.run(["git", "archive", "--format=tar", f"--output={archive}", REFERENCE, "modfiles"], cwd=ROOT, check=True)
                with tarfile.open(archive) as package:
                    package.extractall(mods, filter="data")
                (mods / "modfiles").rename(mods / "factoryplanner")
            elif args.archive:
                shutil.copy2(args.archive, mods / args.archive.name)
            else:
                shutil.copytree(ROOT / "modfiles", mods / "factoryplanner")
            tester = mods / "factoryplanner-test"
            tester.mkdir()
            tester.joinpath("info.json").write_text(json.dumps({"name": "factoryplanner-test", "version": "2.1.1" if phase == "removed" else "2.1.0",
                "title": "Persistence validation", "author": "test", "factorio_version": "2.1", "dependencies": ["factoryplanner", "(?) quality"]}))
            tester.joinpath("options.lua").write_text(f'return {{legacy={str(phase == "legacy").lower()}, development_upgrade={str(previous_save is not None).lower()}, remove_quality={str(phase == "removed").lower()}, run_id="{run_id}"}}\n')
            shutil.copyfile(ROOT / "tests/validation/persistence.lua", tester / "runner.lua")
            shutil.copyfile(ROOT / "tests/validation/persistence-data.lua", tester / "data.lua")
            # Reload with exactly the same scripts and prototypes as the saved quality phase.
            if phase == "reloaded" and not previous_save:
                shutil.copyfile(workspace / "quality/mods/factoryplanner-test/options.lua", tester / "options.lua")
            mods.joinpath("mod-list.json").write_text(json.dumps({"mods": [
                {"name": name, "enabled": name in ("base", "factoryplanner", "factoryplanner-test") or (name in ("quality", "recycler") and phase != "legacy")}
                for name in ("base", "quality", "recycler", "space-age", "elevated-rails", "factoryplanner", "factoryplanner-test")]}))
            destination = instance / "saves" / f"{run_id}-{phase}.zip"
            assert not destination.exists()
            run_server(mods, source, destination, phase, evidence / f"{phase}.log", settings)
            source = destination
            print(f"✓ {phase}: real save written, archive checked, process stopped", flush=True)
        report = evidence / "report.md"
        if previous_save:
            report.write_text("# Mise à jour d’une sauvegarde de développement\n\n"
                "Un processus indépendant recharge une copie de la phase qualité d’une version antérieure. "
                "Il vérifie les objectifs, les qualités, les choix de flux et les modules du minage, "
                "écrit une sauvegarde réelle, contrôle son archive et termine le serveur.\n\n"
                f"Source copiée : `{previous_save}`. Version chargée : "
                f"`{json.loads((ROOT / 'modfiles/info.json').read_text())['version']}`.\n")
        else:
            report.write_text("# Validation des sauvegardes\n\n"
            "Quatre exécutions indépendantes dans des serveurs liés à 127.0.0.1, sans visibilité publique ni LAN. "
            "Chaque phase vérifie ses assertions, écrit une véritable sauvegarde, contrôle son archive et termine le processus.\n\n"
            "- Référence officielle 2.1.19 : trois plans ordinaires, un par solveur.\n"
            f"- Migration vers {json.loads((ROOT / 'modfiles/info.json').read_text())['version']} : qualités normales et bilans conservés ; nouveaux plans qualifiés.\n"
            "- Réouverture sans changement des scripts : résultats, qualités et modules du minage conservés.\n"
            "- Retrait d’une qualité de test : référence invalidée sans conversion en normal.\n\n"
            f"Référence Git : `{REFERENCE}`. Journaux et sauvegardes : `{evidence}` et `{instance / 'saves'}`.\n")
        print(f"Rapport : {report}")


if __name__ == "__main__":
    main()
