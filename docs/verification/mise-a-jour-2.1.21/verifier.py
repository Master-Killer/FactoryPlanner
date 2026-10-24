#!/usr/bin/env python3
"""Run the pinned upstream comparison in isolated Factorio directories."""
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
REVISIONS = {
    'old': '537e38231cd9521973dca4a319e4b355658f59e7',
    'drop': '233d551c61fbdb3bcf8b6c5394801a0d429fa62c',
    'new': 'ca6e3f15e355c136ec5bb0f9b5c7c8bdfb2dacbd',
    'branch': '553521cb5ee6e1eedc9f04ed5f14157a4c07a7ca',
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path, help='New directory for sources and logs')
    args = parser.parse_args()
    executable = Path(os.environ['FACTORIO']).resolve(strict=True)
    args.output.mkdir(parents=True, exist_ok=False)
    output = args.output.resolve()
    sources = {}
    for label, revision in REVISIONS.items():
        source = output / ('source-' + label)
        source.mkdir()
        archive = subprocess.check_output(
            ['git', 'archive', revision, 'modfiles', 'tests'], cwd=ROOT)
        with tarfile.open(fileobj=io.BytesIO(archive)) as package:
            package.extractall(source, filter='data')
        sources[label] = source

    def run(name, label, case=None, suite_name=None, configuration='normal', space_age=False):
        directory = output / name
        mods = directory / 'mods'
        mods.mkdir(parents=True)
        shutil.copytree(sources[label] / 'modfiles', mods / 'factoryplanner')
        tester = mods / 'factoryplanner-test'
        harness = sources['new' if suite_name else 'branch'] / 'tests' / 'mod'
        shutil.copytree(harness, tester)
        suite = tester / 'suite'
        if suite_name:
            shutil.copytree(sources['new'] / 'tests' / 'suites' / suite_name, suite)
        else:
            suite.mkdir()
            shutil.copyfile(HERE / case, suite / 'audit.lua')
            (suite / 'suite.lua').write_text(
                "return {{name='normal',cases={testAudit=require('suite.audit')}}}\n")
            if space_age:
                export = (ROOT / 'docs/reproductions/simplex-officiel-sans-qualite/plan.txt').read_text().strip()
                (suite / 'export.lua').write_text('return [=[' + export + ']=]')
        (tester / 'options.lua').write_text(
            f"return {{configuration='{configuration}',filter='',screenshots=false}}\n")
        enabled = {'base', 'factoryplanner', 'factoryplanner-test'}
        if suite_name:
            enabled.add('recycler')
        if space_age:
            enabled.update({'recycler', 'quality', 'space-age', 'elevated-rails'})
        (mods / 'mod-list.json').write_text(json.dumps({'mods': [
            {'name': name, 'enabled': name in enabled} for name in
            ['base', 'recycler', 'quality', 'space-age', 'elevated-rails', 'factoryplanner', 'factoryplanner-test']]}))
        config = directory / 'config.ini'
        config.write_text(f'[path]\nread-data={executable.parent.parent / "data"}\nwrite-data={directory}\n')
        logfile = directory / 'native.log'
        with logfile.open('w') as stream:
            result = subprocess.run([
                str(executable), '--config', str(config), '--mod-directory', str(mods),
                '--disable-audio', '--benchmark', str(sources['branch'] / 'tests/test.zip'),
                '--benchmark-ticks', '1'], stdout=stream, stderr=subprocess.STDOUT, timeout=120)
        log = logfile.read_text()
        markers = [line for line in log.splitlines() if 'FPTEST_RESULT' in line]
        print(f'- {name} : code {result.returncode} ; ' + (' ; '.join(markers) or 'résultat absent'), flush=True)
        if result.returncode or not markers or '✗' in log:
            raise RuntimeError(f'Validation failed: {logfile}')

    for label in REVISIONS:
        run(label, label, case='audit.lua')
    for label in ['old', 'new', 'branch']:
        run('real-' + label, label, case='reproduction.lua', space_age=True)
    for suite, configuration in [('solver', 'normal'), ('lib', 'normal'),
                                  ('generator', 'normal'), ('generator', 'item-recipes'),
                                  ('generator', 'research-durability')]:
        run('official-' + suite + '-' + configuration, 'new', suite_name=suite, configuration=configuration)


if __name__ == '__main__':
    main()
