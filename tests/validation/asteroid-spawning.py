#!/usr/bin/env python3
"""Compare native spawning with the collection model on five controlled route positions."""
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]


def main():
    executable = Path(os.environ['FACTORIO']).resolve()
    read_data = executable.parent.parent / 'data'
    if not read_data.is_dir():
        raise RuntimeError('This probe expects the locally installed macOS Factorio data directory.')
    output = ROOT / '.git/quality-validation'
    output.mkdir(exist_ok=True, parents=True)
    with tempfile.TemporaryDirectory(prefix='fp-asteroid-spawning-', dir='/private/tmp') as temporary:
        workspace = Path(temporary)
        mods = workspace / 'mods'
        probe = mods / 'asteroid-calibration'
        shutil.copytree(ROOT / 'tests/validation/asteroid-spawning', probe)
        (probe / 'info.json').write_text(json.dumps({'name':'asteroid-calibration','version':'0.1.0',
            'title':'Isolated asteroid interpolation probe','author':'test','factorio_version':'2.1',
            'dependencies':['space-age']}))
        (mods / 'mod-list.json').write_text(json.dumps({'mods':[{'name':name,'enabled':True}
            for name in ['base','quality','space-age','elevated-rails','asteroid-calibration']]}))
        config = workspace / 'config.ini'
        config.write_text(f'[path]\nread-data={read_data}\nwrite-data={workspace}\n')
        run = subprocess.run([str(executable), '-c', str(config), '--mod-directory', str(mods),
            '--benchmark', str(ROOT / 'tests/test.zip'), '--benchmark-ticks', '24000'],
            text=True, capture_output=True, timeout=120)
        log = run.stdout + run.stderr
        (output / 'asteroid-spawning.log').write_text(log)
        rows = re.findall(r'ASTEROID_SAMPLE ([0-9.]+) (\d+) (\d+) (\d+)', log)
        assert run.returncode == 0 and len(rows) == 5, 'Native probe did not complete'
        report = ['# Vérification native des apparitions d’astéroïdes', '',
            'Méthode : cinq plateformes identiques maintenues à 10, 30, 50, 70 et 90 % d’une connexion synthétique. '
            'Après 2 000 ticks d’amorçage, comptage pendant 22 000 ticks avec suppression des fragments à chaque tick '
            'pour ne compter chaque apparition qu’une fois. Paramètre de fréquence artificiellement réglé à 300 ; '
            'vitesses des fragments identiques. Ce contrôle ne mesure pas la capacité de collecte d’une plateforme.', '',
            'Les deux orbites produisent exclusivement du métal et de l’oxyde, avec des influences de 0,6 et 0,4. '
            'La connexion produit exclusivement du carbone, avec un maximum à 40 % du trajet. '
            'Comparaison à l’addition des trois contributions interpolées linéairement. '
            'Tolérance par proportion : cinq écarts types binomiaux plus 0,5 point de pourcentage ; '
            'au moins 1 000 apparitions par position.', '',
            '| Position | Apparitions | Métal observé / attendu | Carbone observé / attendu | Oxyde observé / attendu |',
            '| --- | ---: | ---: | ---: | ---: |']
        total_count = 0
        for position, *counts in rows:
            x = float(position)
            counts = list(map(int, counts))
            count = sum(counts)
            assert count >= 1000, f'Insufficient sample at {x}: {count}'
            total_count += count
            raw = [max(0, 1-x/0.6), x/0.4 if x<=0.4 else (1-x)/0.6,
                   max(0, 1-(1-x)/0.4)]
            expected = [value/sum(raw) for value in raw]
            cells = []
            for actual, probability in zip(counts, expected):
                observed = actual/count
                tolerance = 5*math.sqrt(probability*(1-probability)/count) + 0.005
                assert abs(observed-probability) <= tolerance, f'Unexpected composition at {x}'
                cells.append(f'{observed*100:.2f} % / {probability*100:.2f} %')
            report.append(f'| {x*100:.0f} % | {count} | ' + ' | '.join(cells) + ' |')
        report.extend(['', f'Total : **{total_count} apparitions distinctes**. Les comparaisons sont conformes.', '',
            'Limites : les apparitions modifiées par script, les vitesses variables, les effets conditionnels, '
            'la géométrie des plateformes réelles et les rendements des collecteurs ne sont pas validés par ce contrôle.', ''])
        destination = output / 'asteroid-spawning.md'
        destination.write_text('\n'.join(report))
        print(f'Contrôle natif conforme ; rapport : {destination}')


if __name__ == '__main__':
    main()
