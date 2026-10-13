#!/usr/bin/env python3
"""Build an identified development archive without publishing or installing it."""

import hashlib
import json
from pathlib import Path
import subprocess
import zipfile

ROOT=Path(__file__).resolve().parents[2]


def main():
    metadata=json.loads((ROOT/"modfiles/info.json").read_text())
    prefix=f'{metadata["name"]}_{metadata["version"]}'
    git=Path(subprocess.check_output(["git","rev-parse","--absolute-git-dir"],cwd=ROOT,text=True).strip())
    destination=git/"quality-validation/artifacts"; destination.mkdir(parents=True,exist_ok=True)
    archive=destination/f"{prefix}.zip"
    with zipfile.ZipFile(archive,"w",compression=zipfile.ZIP_DEFLATED) as output:
        for source in sorted((ROOT/"modfiles").rglob("*")):
            relative=source.relative_to(ROOT/"modfiles")
            if source.is_file() and not any(part.startswith(".") or part=="tmp" for part in relative.parts):
                output.write(source,f"{prefix}/{relative.as_posix()}")
        output.write(ROOT/"LICENSE.md",f"{prefix}/LICENSE.md")
        output.write(ROOT/"locale/LICENSE.md",f"{prefix}/locale/LICENSE.md")
        for source in sorted((ROOT/"locale").glob("*/config.cfg")):
            output.write(source,f"{prefix}/locale/{source.parent.name}/config.cfg")
        output.writestr(f"{prefix}/QUALITY-DEVELOPMENT.md",
            "# Version de développement — qualité et Simplex\n\n"
            "Basée sur Factory Planner 2.1.18 ; cette archive 2.2.0 n’est pas une publication officielle.\n\n"
            "Prise en charge : objectifs et recettes qualifiés, coproduits, consommation et recyclage Simplex, "
            "minage avec modules qualité, carburants et résidus, décomposition et recherche. "
            "Tous les étages d’un plan qualité doivent utiliser Simplex. Les débits sont des moyennes.\n\n"
            "Par défaut, les intermédiaires produits sur place sont fermés aux imports. Le bas de page permet de choisir "
            "contraint/libre par objet et qualité, avec recalcul immédiat ; le clic droit règle le sens autorisé. "
            "Les besoins externes non configurés gardent leurs règles. "
            "Les sous-étages restent proportionnels. Le mode futur suppose explicitement toutes qualités débloquées.\n\n"
            "Limites : cultures/lancements et certaines règles de mods non validés ; qualités cachées et chaines "
            "personnalisées à compléter ; exigences multiples par nombre de machines à vérifier. "
            "Ne pas importer ces plans dans un ancien mod en supposant que leurs qualités seront conservées.\n\n"
            "Essayer dans une instance séparée, avec une copie de sauvegarde. Ne pas revenir à une version ancienne "
            "en écrasant l’unique copie d’un plan qualifié. Les traductions existantes sont conservées ; "
            "les nouveaux libellés utilisent le repli anglais.\n")
    with zipfile.ZipFile(archive) as result:
        assert result.testzip() is None
        assert json.loads(result.read(f"{prefix}/info.json"))["version"]==metadata["version"]
        assert not any("factoryplanner-test" in name for name in result.namelist())
    digest=hashlib.sha256(archive.read_bytes()).hexdigest()
    archive.with_suffix(".zip.sha256").write_text(f"{digest}  {archive.name}\n")
    print(f"Archive vérifiée : {archive}\nSHA-256 : {digest}")


if __name__=="__main__": main()
