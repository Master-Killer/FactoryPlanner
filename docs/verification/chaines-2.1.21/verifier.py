#!/usr/bin/env python3
"""Compare upstream calculation rules on preserved user exports in isolated Factorio."""
import argparse
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import tarfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
CURRENT = '553521cb5ee6e1eedc9f04ed5f14157a4c07a7ca'
UPSTREAM = 'ca6e3f15e355c136ec5bb0f9b5c7c8bdfb2dacbd'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path, help='New directory for sources and logs')
    args = parser.parse_args()
    executable = Path(os.environ['FACTORIO']).resolve(strict=True)
    args.output.mkdir(parents=True, exist_ok=False)
    output = args.output.resolve()
    source = output / 'source'
    source.mkdir()
    archive = subprocess.check_output(['git', 'archive', CURRENT, 'modfiles', 'tests'], cwd=ROOT)
    with tarfile.open(fileobj=io.BytesIO(archive)) as package:
        package.extractall(source, filter='data')
    cases = [{'label': path.stem, 'source': path} for path in sorted((HERE / 'exports').glob('*.txt'))]
    for label, adjustment in [('nouveau-electromagnetique-gaussien', 'simplex'),
                              ('ancien-recyclage-electromagnetique', 'closed'),
                              ('ancien-recyclage-electromagnetique', 'local_accumulator')]:
        cases.append({'label': label + '-' + adjustment, 'source': HERE / 'exports' / (label + '.txt'),
                      'adjustment': adjustment})
    for variant, profile in [('actuel', 'all'), ('amont-adapte', 'all'),
                             ('actuel', 'rare'), ('amont-adapte', 'rare')]:
        run = output / (variant + '-' + profile)
        mods = run / 'mods'
        mods.mkdir(parents=True)
        shutil.copytree(source / 'modfiles', mods / 'factoryplanner')
        if variant == 'amont-adapte':
            engine = mods / 'factoryplanner/backend/calculation/simplex_engine.lua'
            text = engine.read_text()
            previous = 'or not floor_data.quality_enabled and cycled_intermediates[item_key]'
            assert text.count(previous) == 1
            engine.write_text(text.replace(previous, 'or intermediates[item_key]'))
            for name in ['gaussian_engine', 'sequential_engine']:
                text = subprocess.check_output([
                    'git', 'show', f'{UPSTREAM}:modfiles/backend/calculation/{name}.lua'], cwd=ROOT, text=True)
                previous = f'function {name}.solve_floor(factory_data, floor_id)'
                assert text.count(previous) == 1
                adaptation = '''
    -- Adapt the fork's product-only targets to the upstream data contract.
    factory_data.products = {}
    for _, candidate in pairs(factory_data.floor_data_map) do
        if candidate.level == 1 then factory_data.products = candidate.products end
    end
    factory_data.ingredients = {}
'''
                (mods / f'factoryplanner/backend/calculation/{name}.lua').write_text(
                    text.replace(previous, previous + adaptation))
        tester = mods / 'factoryplanner-test'
        shutil.copytree(source / 'tests/mod', tester)
        suite = tester / 'suite'
        suite.mkdir()
        shutil.copyfile(HERE / 'chaines.lua', suite / 'chains.lua')
        exports = ['return {']
        for case in cases:
            exports.append("{label='" + case['label'] + "',adjust='" + case.get('adjustment', '')
                           + "',export=[=[" + case['source'].read_text().strip() + "]=]},")
        (suite / 'exports.lua').write_text('\n'.join(exports + ['}']))
        (suite / 'suite.lua').write_text("return {{name='normal',cases={testUserChains=require('suite.chains')}}}")
        (tester / 'options.lua').write_text(
            f"return {{configuration='normal',filter='',profile='{profile}',variant='{variant}'}}")
        (mods / 'mod-list.json').write_text(json.dumps({'mods': [
            {'name': name, 'enabled': True} for name in ['base', 'recycler', 'quality', 'space-age',
                                                       'elevated-rails', 'factoryplanner', 'factoryplanner-test']]}))
        config = run / 'config.ini'
        config.write_text(f'[path]\nread-data={executable.parent.parent / "data"}\nwrite-data={run}\n')
        with (run / 'native.log').open('w') as stream:
            result = subprocess.run([
                str(executable), '--config', str(config), '--mod-directory', str(mods), '--disable-audio',
                '--benchmark', str(source / 'tests/test.zip'), '--benchmark-ticks', '1'],
                stdout=stream, stderr=subprocess.STDOUT, timeout=180)
        text = (run / 'native.log').read_text()
        records = [json.loads(line.split('CHAIN_SNAPSHOT ', 1)[1])
                   for line in text.splitlines() if 'CHAIN_SNAPSHOT ' in line]
        (run / 'observations.json').write_text(json.dumps(records, ensure_ascii=False, indent=2))
        print(f'- {variant}, profil {profile} : code {result.returncode} ; {len(records)} observations.', flush=True)
        assert result.returncode == 0 and len(records) == len(cases) * 3
        assert all(not record.get('error') for record in records)


if __name__ == '__main__':
    main()
