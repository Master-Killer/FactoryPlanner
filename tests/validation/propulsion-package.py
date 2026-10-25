#!/usr/bin/env python3
"""Validate a packaged Space Age build in French and English, optionally rendering its UI."""
from pathlib import Path
import argparse
import json
import os
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('archive', type=Path)
    parser.add_argument('--graphics', action='store_true')
    parser.add_argument('--graphics-case', choices=['testCollectorEstimates', 'testAsteroidChain'],
                        default='testCollectorEstimates')
    args = parser.parse_args()
    executable = Path(os.environ['FACTORIO']).resolve()
    read_data = executable.parent.parent / 'data'
    if not read_data.is_dir():
        read_data = executable.parent.parent.parent / 'data'
    if not read_data.is_dir():
        raise RuntimeError('Cannot locate the installed Factorio data directory')
    workspace = Path(tempfile.mkdtemp(prefix='fp-propulsion-package-', dir='/private/tmp'))
    mods = workspace / 'mods'
    mods.mkdir()
    shutil.copy2(args.archive, mods / args.archive.name)
    probe = mods / 'factoryplanner-test'
    shutil.copytree(ROOT / 'tests/mod', probe)
    shutil.copytree(ROOT / 'tests/suites/space-age', probe / 'suite')
    metadata = json.loads((probe / 'info.json').read_text())
    metadata['spoiling_required'] = True
    (probe / 'info.json').write_text(json.dumps(metadata))
    names = ['base', 'quality', 'space-age', 'elevated-rails', 'factoryplanner', 'factoryplanner-test']
    (mods / 'mod-list.json').write_text(json.dumps({'mods': [dict(name=n, enabled=True) for n in names]}))
    runs = [('fr', False), ('en', False)]
    if args.graphics:
        runs.append(('fr', True))
    for language, graphics in runs:
        label = language + ('-graphics' if graphics else '')
        userdata = workspace / label
        userdata.mkdir()
        config = userdata / 'config.ini'
        config.write_text(f'[path]\nread-data={read_data}\nwrite-data={userdata}\n'
                          f'[general]\nlocale={language}\n[other]\nhide-achievement-popups=true\n')
        case_filter = args.graphics_case if graphics else ''
        (probe / 'options.lua').write_text('return {configuration="normal", filter="' + case_filter
            + '", screenshots=' + ('true' if graphics else 'false') + '}\n')
        ticks = 80 if graphics else 1
        command = [str(executable), '-c', str(config), '--mod-directory', str(mods), '--disable-audio',
                   '--benchmark-graphics' if graphics else '--benchmark', str(ROOT / 'tests/test.zip'),
                   '--benchmark-ticks', str(ticks)]
        if graphics:
            command.extend(['--window-size', '1920x1080'])
        run = subprocess.run(command, text=True, capture_output=True, timeout=180)
        log = run.stdout + run.stderr
        (workspace / (label + '.log')).write_text(log)
        results = re.findall(r'FPTEST_RESULT (\d+) (\d+)', log)
        completed = len(results) == 1 and int(results[0][0]) > 0 and results[0][1] == '0'
        if graphics:
            if args.graphics_case == 'testAsteroidChain':
                images = userdata / 'script-output/asteroid-chain'
                expected = ['chain', 'collector', 'environment']
            else:
                images = userdata / 'script-output/propulsion-ui'
                expected = ['collectors', 'collector-settings', 'compact', 'thrust', 'target', 'impulse', 'factoriopedia']
            completed = completed and all((images / (name + '.png')).is_file() for name in expected)
        else:
            completed = completed and f'Performed {ticks} updates' in log
        if run.returncode or not completed:
            raise RuntimeError(f'Packaged validation failed: {workspace / (label + ".log")}')
        noun = 'contrôle conforme' if results[0][0] == '1' else 'contrôles conformes'
        print(f'Paquet chargé en {language} : {results[0][0]} {noun}'
              + (' ; rendu natif terminé.' if graphics else '.'))
    print(f'Journaux et captures : {workspace}')


if __name__ == '__main__':
    main()
