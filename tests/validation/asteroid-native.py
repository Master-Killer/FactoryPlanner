#!/usr/bin/env python3
"""Check real bullet damage and observe collector cycles in isolated Space Age instances."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--factorio', required=True, type=Path)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    root = args.output or Path(tempfile.mkdtemp(prefix='fp-asteroid-native-'))
    root.mkdir(parents=True, exist_ok=True)
    repository = Path(__file__).resolve().parents[2]
    executable = args.factorio.resolve()
    read_data = executable.parent.parent / 'data'
    if not read_data.is_dir():
        read_data = executable.parent.parent / 'share/factorio/data'
    for name, ticks, expected in [('weapons', 1800, 'WEAPON_COMPLETE 13'),
                                   ('collector', 12000, 'COLLECTOR_COMPLETE 24')]:
        instance = root / name
        mod = instance / 'mods/asteroid-chain-probe'
        mod.mkdir(parents=True, exist_ok=True)
        (mod / 'control.lua').write_text((Path(__file__).parent / f'asteroid-{name}-probe.lua').read_text())
        (mod / 'info.json').write_text(json.dumps(dict(name='asteroid-chain-probe', version='0.1.0',
            title='Isolated asteroid chain probe', author='test', factorio_version='2.1', dependencies=['space-age'])))
        (instance / 'mods/mod-list.json').write_text(json.dumps({'mods': [dict(name=n, enabled=True)
            for n in ['base', 'quality', 'elevated-rails', 'space-age', 'asteroid-chain-probe']]}))
        config = instance / 'config.ini'
        config.write_text(f'[path]\nread-data={read_data}\nwrite-data={instance}\n')
        process = subprocess.run([str(executable), '-c', str(config), '--mod-directory', str(instance / 'mods'),
            '--disable-audio', '--benchmark', str(repository / 'tests/test.zip'), '--benchmark-ticks', str(ticks)],
            text=True, capture_output=True, timeout=120)
        output = process.stdout + process.stderr
        logfile = instance / 'verification.log'
        logfile.write_text(output)
        if process.returncode or expected not in output:
            raise RuntimeError(f'{name}: native verification failed; see {logfile}')
        print(f'{name}: verified; evidence: {logfile}')
    print('Method: 13 real bullet impacts; 24 first-capture observations, not a sustained-throughput benchmark.')


if __name__ == '__main__':
    main()
