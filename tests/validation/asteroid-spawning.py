#!/usr/bin/env python3
"""Compare absolute native spawning across fifteen geometry and motion cases."""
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
            '--disable-audio', '--benchmark', str(ROOT / 'tests/test.zip'), '--benchmark-ticks', '24000'],
            text=True, capture_output=True, timeout=120)
        log = run.stdout + run.stderr
        (output / 'asteroid-spawning.log').write_text(log)
        rows = re.findall(r'SPAWN_ABSOLUTE (orbit|route) (\d+) (\d+) ([0-9.]+) (\d+) (\d+) (\d+) (\d+)', log)
        assert run.returncode == 0 and len(rows) == 15, 'Native probe did not complete'
        report = ['# Débits natifs d’apparition', '',
            'Méthode : quinze plateformes isolées, trois dimensions et cinq états (orbite, trajet arrêté, '
            'trajet à 6, 12 ou 120 km/s), position maintenue à 50 %. Fragments supprimés à chaque tick pour '
            'compter chaque apparition une seule fois. Amorçage 2 000 ticks, mesure 22 000 ticks ; fréquence '
            'de carte fixée à 25 pour obtenir un échantillon suffisant. Comparaison des nombres absolus '
            'à la formule publiée par Rseding, tolérance de cinq écarts types de Poisson plus une apparition. '
            'Ce contrôle ne mesure pas les captures.', '',
            '| Origine | Dimensions | Vitesse | Apparitions observées / attendues |', '|---|---|---:|---:|']
        total_count = 0
        for kind, width, height, speed, *tail in rows:
            width,height,speed=int(width),int(height),float(speed)
            counts=list(map(int,tail[:3]));ticks=int(tail[3])
            span=width+height+216; moving=span+(width+96)*speed/6
            if kind=='orbit': expected=[.01*span,0,0]
            else:
                main=.1*span if speed<12 else moving
                endpoint=moving if speed>0 else .1*span
                expected=[.01*(1-.5/.6)*endpoint,.01*((1-.5)/.6)*main,0]
            expected=[x*25/1024*ticks for x in expected]
            for observed,mean in zip(counts,expected):
                assert abs(observed-mean)<=5*math.sqrt(mean)+1, (kind,width,height,speed,observed,mean)
            count=sum(counts);total_count+=count
            report.append(f'| {kind} | {width} × {height} | {speed:g} km/s | {count} / {sum(expected):.1f} |')
        report.extend(['',f'Total : **{total_count} apparitions distinctes**. Quinze comparaisons conformes.',
            '', 'Source primaire : https://gist.github.com/Rseding91/aecc426adc32039844f6d43bf3f3c63f', ''])
        destination = output / 'asteroid-spawning.md'
        destination.write_text('\n'.join(report))
        print(f'Contrôle natif conforme ; rapport : {destination}')


if __name__ == '__main__':
    main()
