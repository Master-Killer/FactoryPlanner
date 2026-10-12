#!/usr/bin/env python3
"""Collect native profiler measurements and publish a Markdown report."""

from collections import defaultdict
import json
import os
from pathlib import Path
import re
import shutil
import statistics
import subprocess
import tarfile
import tempfile

from persistence import ROOT, REFERENCE, WRAPPER


def main():
    if not os.environ.get("FACTORIO"):
        raise RuntimeError("Set FACTORIO to the existing executable.")
    os.environ.setdefault("FACTORIO_USERDATA", "/private/tmp/fp-quality-no-user-config")
    os.environ.pop("FACTORIO_GUI_LAUNCH", None)
    instance=Path(subprocess.check_output(["bash",str(WRAPPER),"--instance"],cwd=ROOT,text=True).strip())
    samples=defaultdict(list)
    with tempfile.TemporaryDirectory(prefix="fp-quality-performance-",dir="/private/tmp") as temporary:
        workspace=Path(temporary)
        evidence=instance.parent.parent/"quality-validation"/workspace.name
        evidence.mkdir(parents=True)
        for repetition in range(1,4):
            for mode in ("reference","ordinary","quality"):
                mods=workspace/f"{repetition}-{mode}"/"mods"; mods.mkdir(parents=True)
                if mode=="reference":
                    archive=workspace/"reference.tar"
                    subprocess.run(["git","archive","--format=tar",f"--output={archive}",REFERENCE,"modfiles"],cwd=ROOT,check=True)
                    with tarfile.open(archive) as package: package.extractall(mods,filter="data")
                    (mods/"modfiles").rename(mods/"factoryplanner")
                else: shutil.copytree(ROOT/"modfiles",mods/"factoryplanner")
                tester=mods/"factoryplanner-test"; tester.mkdir()
                tester.joinpath("info.json").write_text(json.dumps({"name":"factoryplanner-test","version":"2.1.0",
                    "title":"Performance validation","author":"test","factorio_version":"2.1","dependencies":["factoryplanner","(?) quality"]}))
                tester.joinpath("options.lua").write_text(f'return {{mode="{mode}",quality={str(mode=="quality").lower()}}}\n')
                shutil.copyfile(ROOT/"tests/validation/performance.lua",tester/"runner.lua")
                shutil.copyfile(ROOT/"tests/validation/performance-data.lua",tester/"data.lua")
                mods.joinpath("mod-list.json").write_text(json.dumps({"mods":[{"name":name,"enabled":name in
                    ("base","quality","recycler","factoryplanner","factoryplanner-test")} for name in
                    ("base","quality","recycler","space-age","elevated-rails","factoryplanner","factoryplanner-test")]}))
                logfile=evidence/f"{repetition}-{mode}.log"
                with logfile.open("w") as output:
                    result=subprocess.run(["bash",str(WRAPPER),"--mod-directory",str(mods),"--benchmark",str(ROOT/"tests/test.zip"),
                        "--benchmark-ticks","1"],cwd=ROOT,stdout=output,stderr=subprocess.STDOUT,timeout=180)
                log=logfile.read_text()
                if result.returncode or "FP_H_PERFORMANCE_PASS" not in log or "Error while running event" in log:
                    raise RuntimeError(f"Measurement failed: {logfile}\n"+"\n".join(log.splitlines()[-15:]))
                matches=re.findall(r"FP_H_METRIC (generation|solve|ui) (reference|ordinary|quality) (\d+) (\d+) (?:Duration:\s*)?([\d.]+)\s*ms",log)
                if sum(record[0]!="generation" for record in matches)!=30 or not any(record[0]=="generation" for record in matches):
                    raise RuntimeError(f"Missing native profiler records: {logfile}")
                identities=set()
                generation=0
                for kind,label,size,sample,value in matches:
                    identity=(kind,label,size,sample)
                    assert identity not in identities; identities.add(identity)
                    if kind=="generation": generation+=float(value)
                    else: samples[(kind,label,int(size))].append(float(value))
                samples[("generation",mode,0)].append(generation)
                print(f"✓ process {repetition}, {mode}: {len(matches)} native measurements",flush=True)
        lines=["# Mesures dans Factorio","","Méthode : trois processus indépendants par mode ; trois échauffements puis cinq observations par taille et processus. "
            "Les médianes de résolution et de construction GUI regroupent 15 observations par case. La génération cumule tous ses appels pendant chaque chargement, puis prend la médiane de trois chargements par mode. "
            "Les bases Simplex sont effacées avant chaque résolution. Le temps vient de LuaProfiler ; aucune durée d’appel d’outil n’est utilisée.","",
            "La référence officielle et la branche ordinaire utilisent les mêmes problèmes et le même jeu de mods. Le mode qualité utilise des modules sur chaque étape : "
            "il représente un autre problème et ne permet pas de calculer un gain par rapport à l’officielle. Les plans sont des chaines synthétiques acycliques de 10, 50 et 100 recettes.","",
            "| Mesure | Lignes | Officielle 2.1.18, ms | Branche ordinaire, ms | Branche qualité, ms |",
            "| --- | --- | --- | --- | --- |"]
        for kind in ("generation","solve","ui"):
            for size in ([0] if kind=="generation" else [10,50,100]):
                values=[statistics.median(samples[(kind,mode,size)]) for mode in ("reference","ordinary","quality")]
                lines.append(f"| {kind} | {size or 'catalogue'} | "+" | ".join(f"{value:.3f}" for value in values)+" |")
        lines.extend(["","La mesure GUI couvre la création et l’actualisation des éléments des vues principale et compacte, pas le coût GPU ni la latence interactive. "
            "Ces chaines ne représentent pas les très grands plans Pyanodon ni les cycles complexes. Les valeurs sont locales à cette machine ; aucun gain général n’est annoncé.",""])
        report=evidence/"report.md"; report.write_text("\n".join(lines))
        print(f"Rapport : {report}")


if __name__=="__main__": main()
