#!/usr/bin/env python3
"""Verify collection profiles across an actual save and a fresh Factorio process."""
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import uuid

ROOT=Path(__file__).resolve().parents[2]
spec=importlib.util.spec_from_file_location('native_persistence',Path(__file__).with_name('persistence.py'))
native=importlib.util.module_from_spec(spec)
spec.loader.exec_module(native)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--upgrade-from", type=Path)
    args=parser.parse_args()
    executable=Path(os.environ['FACTORIO']).resolve()
    os.environ.setdefault('FACTORIO_USERDATA','/private/tmp/fp-quality-no-user-config')
    os.environ.pop('FACTORIO_GUI_LAUNCH',None)
    instance=Path(subprocess.check_output(['bash',str(ROOT/'tests/factorio.sh'),'--instance'],text=True).strip())
    (instance/'saves').mkdir(parents=True,exist_ok=True)
    run_id='asteroids-'+uuid.uuid4().hex[:10]
    evidence=ROOT/'.git/quality-validation'/run_id
    evidence.mkdir(parents=True)
    with tempfile.TemporaryDirectory(prefix='fp-asteroid-save-',dir='/private/tmp') as temporary:
        workspace=Path(temporary)
        mods=workspace/'mods';mods.mkdir()
        if args.upgrade_from:
            shutil.copyfile(args.upgrade_from,mods/args.upgrade_from.name)
        else:
            shutil.copytree(ROOT/'modfiles',mods/'factoryplanner')
        tester=mods/'factoryplanner-test';tester.mkdir()
        (tester/'info.json').write_text(json.dumps({'name':'factoryplanner-test','version':'2.1.0',
            'title':'Asteroid persistence validation','author':'test','factorio_version':'2.1',
            'dependencies':['factoryplanner','space-age']}))
        shutil.copyfile(ROOT/'tests/validation/asteroid-persistence.lua',tester/'runner.lua')
        shutil.copyfile(ROOT/'tests/suites/space-age/asteroid-export.lua',tester/'asteroid-export.lua')
        (tester/'options.lua').write_text(f'return {{run_id="{run_id}"}}\n')
        (mods/'mod-list.json').write_text(json.dumps({'mods':[{'name':name,'enabled':True}
            for name in ['base','space-age','quality','elevated-rails','factoryplanner','factoryplanner-test']]}))
        example=executable.parent.parent/'data/server-settings.example.json'
        config=json.loads(re.sub(r'(?m)^\s*//.*$','',example.read_text()))
        config.update({'name':'Asteroid save validation','visibility':{'public':False,'lan':False},
            'require_user_verification':False,'auto_pause':False,'autosave_interval':0})
        settings=workspace/'server-settings.json';settings.write_text(json.dumps(config))
        source=ROOT/'tests/test.zip'
        fixture_digest=hashlib.sha256(source.read_bytes()).digest()
        for phase in ['seed','reloaded']:
            if phase=='reloaded' and args.upgrade_from:
                (mods/args.upgrade_from.name).unlink()
                shutil.copytree(ROOT/'modfiles',mods/'factoryplanner')
            destination=instance/'saves'/f'{run_id}-{phase}.zip'
            assert not destination.exists()
            # Factorio also saves back to its input on /quit; preserve every reference archive.
            input_copy=workspace/f'{phase}-input.zip'
            shutil.copyfile(source,input_copy)
            native.run_server(mods,input_copy,destination,phase,evidence/f'{phase}.log',settings)
            source=destination
        assert hashlib.sha256((ROOT/'tests/test.zip').read_bytes()).digest()==fixture_digest
        (evidence/'report.md').write_text('# Persistance native de la collecte\n\n'
            'Deux processus Factorio indépendants, liés à 127.0.0.1 sans visibilité publique ni LAN. '
            'Le premier importe l’usine de science spatiale fournie dans deux plans, ajoute une collecte '
            'en orbite de Nauvis et une collecte du trajet Nauvis–Vulcanus, puis écrit une sauvegarde réelle. '
            'Le second recharge cette sauvegarde et vérifie les deux profils, les débits enregistrés, '
            'les qualités des machines et le résultat après recalcul. En mode mise à jour, la seconde instance charge le nouveau code et vérifie la conversion automatique des anciennes sources. Les deux archives sauvegardées sont contrôlées.\n')
        print(f'Sauvegarde et rechargement natifs conformes ; rapport : {evidence / "report.md"}')


if __name__=='__main__': main()
