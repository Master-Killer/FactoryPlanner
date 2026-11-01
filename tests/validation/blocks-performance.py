#!/usr/bin/env python3
"""Measure flat and nested plans with the native profiler and render a Markdown report."""
from collections import defaultdict
import json
import os
from pathlib import Path
import re
import shutil
import statistics
import subprocess
import tempfile
from persistence import ROOT, WRAPPER

def main():
    if not os.environ.get('FACTORIO'):
        raise RuntimeError('Set FACTORIO to the installed executable.')
    instance=Path(subprocess.check_output(['bash',str(WRAPPER),'--instance'],cwd=ROOT,text=True).strip())
    with tempfile.TemporaryDirectory(prefix='fp-blocks-performance-',dir='/private/tmp') as temporary:
        work=Path(temporary)
        evidence=instance.parent.parent/'quality-validation'/work.name
        evidence.mkdir(parents=True)
        samples=defaultdict(list)
        dimensions={}
        for mode in ('flat','blocks'):
            mods=work/mode/'mods';mods.mkdir(parents=True)
            shutil.copytree(ROOT/'modfiles',mods/'factoryplanner')
            tester=mods/'factoryplanner-test';tester.mkdir()
            (tester/'info.json').write_text(json.dumps({'name':'factoryplanner-test','version':'2.1.0',
                'title':'Block profiling','author':'test','factorio_version':'2.1','dependencies':['factoryplanner']}))
            (tester/'options.lua').write_text('return {blocks='+str(mode=='blocks').lower()+'}\n')
            shutil.copyfile(ROOT/'tests/validation/blocks-performance.lua',tester/'runner.lua')
            shutil.copyfile(ROOT/'tests/validation/performance-data.lua',tester/'data.lua')
            (mods/'mod-list.json').write_text(json.dumps({'mods':[{'name':name,'enabled':name in
                ('base','factoryplanner','factoryplanner-test')} for name in
                ('base','quality','recycler','space-age','elevated-rails','factoryplanner','factoryplanner-test')]}))
            log_path=evidence/f'{mode}.log'
            with log_path.open('w') as stream:
                result=subprocess.run(['bash',str(WRAPPER),'--mod-directory',str(mods),'--benchmark',str(ROOT/'tests/test.zip'),
                    '--benchmark-ticks','1'],cwd=ROOT,stdout=stream,stderr=subprocess.STDOUT,timeout=180)
            text=log_path.read_text()
            if result.returncode or 'FP_BLOCK_PERFORMANCE_PASS' not in text or 'Error while running event' in text:
                raise RuntimeError(f'Profiling failed: {log_path}\n'+ '\n'.join(text.splitlines()[-15:]))
            records=re.findall(r'FP_BLOCK_METRIC (\d+) (\d+) (\d+) (\d+) (\d+) (?:Duration:\s*)?([\d.]+)\s*ms\s+(?:Duration:\s*)?([\d.]+)\s*ms',text)
            if len(records)!=45:
                raise RuntimeError(f'Expected 45 measurements, got {len(records)}; see {log_path}')
            for size,depth,sample,rows,cols,total,numeric in records:
                key=mode,int(size),int(depth)
                samples[key].append((float(total),float(numeric)))
                dimensions[key]=int(rows),int(cols)
        lines=['# Mesures du calcul commun des blocs','',
            'Méthode : neuf configurations synthétiques (10, 50 ou 100 recettes ; 1, 3 ou 6 frontières imbriquées), '
            'comparées à la même chaine à plat dans le mode proportionnel. Deux passages de préparation puis cinq mesures '
            'par configuration et mode, soit 90 observations retenues. Les trois séries à plat de chaque taille répètent '
            'le même problème ; elles ne constituent pas des topologies supplémentaires. Un processus indépendant par mode. '
            'Les durées proviennent des profileurs internes de Factorio ; aucun délai d’automatisation n’est inclus. '
            'Le temps total inclut préparation, résolution et restitution ; le temps numérique est mesuré dans SimplexTableau.solve. '
            'Ce corpus explore taille et profondeur de chaines simples, pas les performances d’un ensemble réel de mods avec recyclage.', '',
            '| Mode | Recettes | Frontières | Lignes × colonnes | Médiane totale (ms) | Médiane numérique (ms) |',
            '| --- | ---: | ---: | ---: | ---: | ---: |']
        for key,values in sorted(samples.items()):
            mode,size,depth=key;rows,cols=dimensions[key]
            lines.append(f'| {mode} | {size} | {depth if mode=="blocks" else 0} | {rows} × {cols} | '
                f'{statistics.median(v[0] for v in values):.3f} | {statistics.median(v[1] for v in values):.3f} |')
        report=evidence/'report.md';report.write_text('\n'.join(lines)+'\n')
        print(report.read_text())
        print(f'Rapport : {report}')
if __name__=='__main__':
    main()
