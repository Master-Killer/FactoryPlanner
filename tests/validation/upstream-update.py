#!/usr/bin/env python3
"""Replay preserved user exports against the integrated update in isolated Factorio."""
import argparse
import json
import math
import os
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[2]
CASES = ROOT / 'docs/verification/chaines-2.1.21'


def snapshots(path):
    return [json.loads(line.split('CHAIN_SNAPSHOT ', 1)[1])
            for line in path.read_text().splitlines() if 'CHAIN_SNAPSHOT ' in line]


def compare_snapshots(before, after, key=''):
    """Compare every field, including target rates, surplus, and per-line machine counts."""
    if isinstance(before, dict) and isinstance(after, dict):
        for field in sorted(before.keys() | after.keys()):
            yield from compare_snapshots(before.get(field), after.get(field), f'{key}/{field}')
    elif type(before) in (float, int) and type(after) in (float, int):
        if not math.isclose(before, after, rel_tol=1e-6, abs_tol=1e-8):
            yield key
    elif before != after:
        yield key


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path)
    parser.add_argument('--reference', type=Path, help='Previous output directory from this launcher, on the same Factorio version')
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=False)
    executable = Path(os.environ['FACTORIO']).resolve(strict=True)
    cases = [{'label': path.stem, 'source': path} for path in sorted((CASES / 'exports').glob('*.txt'))]
    for label, adjustment in [('nouveau-electromagnetique-gaussien', 'simplex'),
                              ('ancien-recyclage-electromagnetique', 'local_accumulator')]:
        cases.append({'label': label + '-' + adjustment, 'source': CASES / 'exports' / (label + '.txt'),
                      'adjustment': adjustment})
    rows = []
    differences = []
    for profile in ['all', 'rare']:
        run = args.output / profile
        mods = run / 'mods'
        mods.mkdir(parents=True)
        shutil.copytree(ROOT / 'modfiles', mods / 'factoryplanner')
        tester = mods / 'factoryplanner-test'
        shutil.copytree(ROOT / 'tests/mod', tester)
        suite = tester / 'suite'
        suite.mkdir()
        probe = (CASES / 'chaines.lua').read_text().replace(
            'for _,item in pairs(factory.top_floor.byproducts) do snapshot.surplus[structures.pack_item(item)]=item.amount end',
            'for _,item in pairs(factory.top_floor.products) do snapshot.surplus[structures.pack_item(item)]=item:get_remaining_amount() end')
        (suite / 'chains.lua').write_text(probe)
        (suite / 'exports.lua').write_text('return {\n' + '\n'.join(
            "{label='" + case['label'] + "',adjust='" + case.get('adjustment', '') +
            "',export=[=[" + case['source'].read_text().strip() + "]=]}," for case in cases) + '\n}')
        (suite / 'suite.lua').write_text("return {{name='normal',cases={testUserChains=require('suite.chains')}}}")
        (tester / 'options.lua').write_text(f"return {{benchmark=true, configuration='normal',filter='',profile='{profile}',variant='integrated'}}")
        (mods / 'mod-list.json').write_text(json.dumps({'mods': [{'name': name, 'enabled': True} for name in [
            'base', 'recycler', 'quality', 'space-age', 'elevated-rails', 'factoryplanner', 'factoryplanner-test']]}))
        config = run / 'config.ini'
        config.write_text(f'[path]\nread-data={executable.parent.parent / "data"}\nwrite-data={run.resolve()}\n')
        with (run / 'native.log').open('w') as stream:
            result = subprocess.run([str(executable), '--config', str(config.resolve()), '--mod-directory', str(mods.resolve()),
                '--disable-audio', '--benchmark', str(ROOT / 'tests/test.zip'), '--benchmark-ticks', '1'],
                stdout=stream, stderr=subprocess.STDOUT, timeout=180)
        records = snapshots(run / 'native.log')
        assert result.returncode == 0 and len(records) == len(cases) * 3, run / 'native.log'
        assert not any(record.get('error') for record in records), run / 'native.log'
        baseline_path = (args.reference / profile / 'native.log' if args.reference else
                         CASES / 'journaux' / f'amont-adapte-{profile}.log')
        reference = snapshots(baseline_path)
        baseline = {r['label']: r for r in reference}
        if args.reference:
            assert len(reference) == len(records), baseline_path
            assert not any(record.get('error') for record in reference), baseline_path
        for case in cases:
            observed = [record for record in records if record['label'] == case['label']]
            stripped = [{key: value for key, value in record.items() if key != 'repetition'} for record in observed]
            assert stripped[0] == stripped[1] == stripped[2], case['label']
            actual, before = observed[0], baseline[case['label']]
            assert actual['status'] == before['status'], case['label']
            changes = []
            if actual['status'] == 'solved':
                for identity, target in actual['targets'].items():
                    assert target['actual'] + max(1e-8, abs(target['wanted']) * 1e-6) >= target['wanted'], identity
                for group in ['inputs', 'lines']:
                    for identity in sorted(actual[group].keys() | before[group].keys()):
                        left, right = actual[group].get(identity, 0), before[group].get(identity, 0)
                        if group == 'lines':
                            pairs = [(left.get(key, 0), right.get(key, 0)) for key in ['machines', 'crafts']]
                        else:
                            pairs = [(left, right)]
                        if any(not math.isclose(a, b, rel_tol=1e-6, abs_tol=1e-8) for a, b in pairs):
                            changes.append(group + ': ' + identity)
            if args.reference:
                comparable = lambda record: {k: v for k, v in record.items()
                                             if k not in ('variant', 'repetition')}
                previous = [record for record in reference if record['label'] == case['label']]
                assert len(previous) == len(observed)
                changes = sorted({key for left, right in zip(previous, observed)
                                  for key in compare_snapshots(comparable(left), comparable(right))})
                differences.extend(changes)
            rows.append(f"| {case['label']} | {profile} | {actual['status']} | {len(changes)} |")
            if changes:
                print('Écarts à examiner : ' + case['label'] + ': ' + ', '.join(changes))
    report = args.output / 'rapport.md'
    comparison = ('Comparaison du statut, des objectifs, des entrées, des excédents et des résultats par ligne '
                  'avec le lancement de référence. ' if args.reference else
                  'Comparaison des entrées externes et de chaque ligne avec la simulation amont précédente. ')
    report.write_text('# Vérification des chaines après intégration\n\n'
        'Méthode : neuf exports distincts, deux variantes de diagnostic, deux profils de recherche, '
        'trois imports neufs par cas et profil. Les répétitions sont vérifiées identiques et comptées une seule fois '
        'dans le tableau. ' + comparison +
        'Tolérances relative 10⁻⁶ et absolue 10⁻⁸. Chaque objectif des plans valides atteint sa quantité demandée. '
        'Les deux exports déjà invalides restent exclus de la comparaison numérique.\n\n'
        '| Plan | Profil | Résultat | Écarts |\n| --- | --- | --- | ---: |\n' + '\n'.join(rows) + '\n')
    print(f'Rapport : {report}')
    if differences:
        raise SystemExit(1)


if __name__ == '__main__':
    main()
