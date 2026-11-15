#!/usr/bin/env python3
"""Load the final archive and exercise adjustable blocks in French and English."""
from pathlib import Path
import argparse
import json
import os
import re
import shutil
import subprocess
import tempfile
ROOT=Path(__file__).resolve().parents[2]

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('archive',type=Path)
    parser.add_argument('--graphics',action='store_true')
    args=parser.parse_args()
    executable=Path(os.environ['FACTORIO']).resolve()
    read_data=executable.parent.parent/'data'
    if not read_data.is_dir():read_data=executable.parent.parent.parent/'data'
    workspace=Path(tempfile.mkdtemp(prefix='fp-blocks-package-',dir='/private/tmp'))
    for language in ('fr','en'):
        runs=[('solver','testAdjustableBlocks',False,'local'),('quality','testAdjustableNativeBlocks',False,'local')]
        if args.graphics:runs.extend([('solver','testAdjustableBlocks',True,'local'),('solver','testAdjustableBlocks',True,'global'),('solver','testAdjustableBlocks',True,'conversion'),('quality','testAdjustableNativeBlocks',True,'local')])
        for suite,case,graphics,scope in runs:
            label=f'{language}-{suite}'+('-graphics-'+scope if graphics else '')
            userdata=workspace/label;mods=userdata/'mods';mods.mkdir(parents=True)
            shutil.copy2(args.archive,mods/args.archive.name)
            probe=mods/'factoryplanner-test';shutil.copytree(ROOT/'tests/mod',probe)
            shutil.copytree(ROOT/'tests/suites'/suite,probe/'suite')
            metadata=json.loads((probe/'info.json').read_text());metadata['spoiling_required']=True
            (probe/'info.json').write_text(json.dumps(metadata))
            (probe/'options.lua').write_text(f'return {{benchmark=true, configuration="normal", filter="{case}", screenshots={str(graphics).lower()}, screenshot_scope="{scope}"}}\n')
            (mods/'mod-list.json').write_text(json.dumps({'mods':[{'name':name,'enabled':name in
                ('base','quality','recycler','factoryplanner','factoryplanner-test')} for name in
                ('base','quality','recycler','space-age','elevated-rails','factoryplanner','factoryplanner-test')]}))
            config=userdata/'config.ini'
            config.write_text(f'[path]\nread-data={read_data}\nwrite-data={userdata}\n[general]\nlocale={language}\n'
                '[other]\nhide-achievement-popups=true\n')
            ticks=650 if suite=='quality' else 40 if graphics else 1
            command=[str(executable),'-c',str(config),'--mod-directory',str(mods),'--disable-audio',
                '--benchmark-graphics' if graphics else '--benchmark',str(ROOT/'tests/test.zip'),'--benchmark-ticks',str(ticks)]
            if graphics:command.extend(['--window-size','1920x1080'])
            run=subprocess.run(command,text=True,capture_output=True,timeout=180)
            log=run.stdout+run.stderr;(workspace/(label+'.log')).write_text(log)
            results=re.findall(r'FPTEST_RESULT (\d+) (\d+)',log)
            if run.returncode or results!=[('1','0')] or 'Error while running event' in log:
                raise RuntimeError(f'Final archive validation failed: {workspace/(label+".log")}\n'+ '\n'.join(log.splitlines()[-12:]))
            if graphics:
                names=['adjustable-native-quality'] if suite=='quality' else ['adjustable-block-'+scope]
                for name in names:
                    if not (userdata/f'script-output/quality-ui/{name}.png').is_file():
                        raise RuntimeError(f'Missing {name} screenshot in {userdata}')
            print(f'✓ {label} : paquet chargé, scénario conforme'+', captures produites.' if graphics else f'✓ {label} : paquet chargé, scénario conforme.',flush=True)
    print(f'Journaux et captures : {workspace}')
if __name__=='__main__':main()
