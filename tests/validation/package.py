#!/usr/bin/env python3
"""Build an identified development archive without publishing or installing it."""

import hashlib
import json
import os
import re
import tempfile
from pathlib import Path
import subprocess
import zipfile

ROOT=Path(__file__).resolve().parents[2]


def release_changelog(text):
    """Exclude the unreleased template: Factorio rejects version 0.0.0."""
    separator = "-" * 99 + "\n"
    sections = text.split(separator)
    return sections[0] + "".join(separator + section for section in sections[1:]
        if not section.startswith("Version: 0.00.00\n"))


def validate_changelog(text):
    """Reject malformed version boundaries before creating the archive."""
    separator = "-" * 99
    previous = None
    versions = set()
    for number, line in enumerate(text.splitlines(), 1):
        if previous == separator or line.startswith("Version:"):
            match = re.fullmatch(r"Version: ([0-9]+)\.([0-9]+)\.([0-9]+)", line)
            version = tuple(map(int, match.groups())) if match else None
            if previous != separator or not version or not any(version) or max(version) > 65535 or version in versions:
                raise ValueError(f"changelog.txt:{number}: expected a unique valid Version after exactly 99 dashes")
            versions.add(version)
        previous = line
    if not versions or previous == separator:
        raise ValueError("changelog.txt: incomplete version section")


def publish_archive(candidate, archive):
    """Keep published versions immutable, including archives used by a running game."""
    if archive.exists():
        with zipfile.ZipFile(candidate) as proposed, zipfile.ZipFile(archive) as existing:
            if set(proposed.namelist()) == set(existing.namelist()) and all(
                    proposed.read(name) == existing.read(name) for name in proposed.namelist()):
                return
        raise RuntimeError("Cette version existe déjà avec un contenu différent. "
                           "Incrémente la version du mod ; l’archive existante est conservée.")
    # Linking a complete candidate publishes it atomically without replacing another writer's file.
    os.link(candidate, archive)


def main():
    metadata=json.loads((ROOT/"modfiles/info.json").read_text())
    changelog = release_changelog((ROOT/"modfiles/changelog.txt").read_text())
    validate_changelog(changelog)
    prefix=f'{metadata["name"]}_{metadata["version"]}'
    git=Path(subprocess.check_output(["git","rev-parse","--absolute-git-dir"],cwd=ROOT,text=True).strip())
    destination=git/"quality-validation/artifacts"; destination.mkdir(parents=True,exist_ok=True)
    archive=destination/f"{prefix}.zip"
    with tempfile.NamedTemporaryFile(prefix=f".{prefix}-", suffix=".zip", dir=destination) as temporary:
        candidate=Path(temporary.name)
        with zipfile.ZipFile(candidate,"w",compression=zipfile.ZIP_DEFLATED) as output:
            for source in sorted((ROOT/"modfiles").rglob("*")):
                relative=source.relative_to(ROOT/"modfiles")
                if source.is_file() and not any(part.startswith(".") or part=="tmp" for part in relative.parts):
                    if relative.as_posix() == "changelog.txt":
                        output.writestr(f"{prefix}/changelog.txt", changelog)
                    else:
                        output.write(source,f"{prefix}/{relative.as_posix()}")
            output.write(ROOT/"LICENSE.md",f"{prefix}/LICENSE.md")
            output.write(ROOT/"locale/LICENSE.md",f"{prefix}/locale/LICENSE.md")
            for source in sorted((ROOT/"locale").glob("*/config.cfg")):
                if source.parent.name == "en": continue  # The fork owns the current English source.
                output.write(source,f"{prefix}/locale/{source.parent.name}/config.cfg")
            output.writestr(f"{prefix}/QUALITY-DEVELOPMENT.md",
                "# Version de développement — qualité et Simplex\n\n"
                f"Basée sur Factory Planner 2.1.23 ; cette archive {metadata['version']} n’est pas une publication officielle.\n\n"
                "Prise en charge : objectifs et recettes qualifiés, coproduits, consommation et recyclage Simplex, "
                "minage avec modules qualité, carburants et résidus, décomposition et recherche par technologie réelle. "
                "Les anciens plans qualifiés conservant leur calcul doivent utiliser Simplex à tous les étages. Les débits sont des moyennes.\n\n"
                "Les objectifs peuvent définir des sorties ou des consommations. Les intermédiaires peuvent être fournis de l’extérieur. Le bas de page permet de choisir "
                "le sens des échanges par objet et qualité. Le clic sélectionne l’objet et le menu modifie la règle. "
                "Les besoins externes non configurés gardent leurs règles. "
                "Les plans Simplex calculent leurs blocs séparément par défaut. Les règles locales d’entrée et de sortie permettent d’ajouter des échanges. Une frontière fermée dans un bloc Simplex indépendant conserve le calcul par bloc. Les poids restent enregistrés mais inactifs dans le calcul commun ; les plans spatiaux conservent leur calcul validé. Le mode futur suppose explicitement toutes qualités débloquées.\n\n"
                "Les anciens objectifs de recherche sont conservés comme références à convertir. "
                "Choisir une technologie explicitement avant de recalculer ces plans.\n\n"
                "Astéroïdes : collecte commune avec proportions de la provenance et surplus conservés. "
                "Choisir une orbite, un trajet ou une destruction depuis les ingrédients ; les étapes "
                "de fragmentation nécessaires sont ajoutées explicitement. Les munitions dépendent des "
                "résistances, des recherches et de leur qualité. Les bonus de broyage restent dans les utilitaires.\n\n"
                "Plateforme : régler les dimensions et la masse dans sa recette, puis calculer la vitesse "
                "et la poussée nécessaires au débit demandé. Imposer un nombre de propulseurs permet "
                "de calculer la vitesse et le débit atteignable ; largeur ou longueur peuvent aussi être résolues. "
                "Les arrivées utilisent les probabilités absolues et la formule native de génération. "
                "Les trajets supposent une vitesse de croisière constante, sans attente. La couverture "
                "des collecteurs reste une estimation de placement, distincte des arrivées natives.\n\n"
                "Propulsion : choisir la poussée comme produit, puis un régime de remplissage de 10, 25, 50 ou 80 %. "
                "Les fluides et le nombre de propulseurs tiennent compte de la qualité de la machine. "
                "La poussée est en MN ; en quantités totales, le produit est une impulsion en MN·s. "
                "La durée d’un trajet et les stocks nécessaires ne sont pas encore simulés.\n\n"
                "Limites : cultures/lancements et certaines règles de mods non validés ; qualités cachées et chaines "
                "personnalisées à compléter ; exigences multiples par nombre de machines à vérifier. "
                "Ne pas importer ces plans dans un ancien mod en supposant que leurs qualités seront conservées.\n\n"
                "Essayer dans une instance séparée, avec une copie de sauvegarde. Ne pas revenir à une version ancienne "
                "en écrasant l’unique copie d’un plan qualifié. Les traductions françaises sont complétées ; "
                "les autres langues peuvent utiliser le repli anglais.\n")
        with zipfile.ZipFile(candidate) as result:
            assert result.testzip() is None
            assert json.loads(result.read(f"{prefix}/info.json"))["version"]==metadata["version"]
            assert not any("factoryplanner-test" in name for name in result.namelist())
        publish_archive(candidate, archive)
    digest=hashlib.sha256(archive.read_bytes()).hexdigest()
    archive.with_suffix(".zip.sha256").write_text(f"{digest}  {archive.name}\n")
    print(f"Archive vérifiée : {archive}\nSHA-256 : {digest}")


if __name__=="__main__": main()
