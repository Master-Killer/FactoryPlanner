#!/usr/bin/env python3
"""Reproduce the supplied factory through Factorio's real UI dispatch, without editing the mod."""
from pathlib import Path
import argparse,hashlib,json,os,re,shutil,subprocess,tempfile
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[2]
def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--graphics',choices=['green-build','project-surplus','baseline','add-belt','add-inserter','add-belt-gear-input','add-inserter-gear-input','right-belt','left-belt','add-belt-provider','add-inserter-provider'])
    parser.add_argument('--plan',type=Path)
    parser.add_argument('--quality',choices=['first','second'])
    parser.add_argument('--locale',choices=['fr','en'],default='fr')
    parser.add_argument('--max-quality',choices=['all','rare'],default='all')
    parser.add_argument('--archive',type=Path,default=ROOT/'.git/quality-validation/artifacts/factoryplanner_2.2.39.zip')
    args=parser.parse_args()
    executable=Path(os.environ.get('FACTORIO','/Users/francoisdevemy/Applications/Factorio 2.1/underlying 2.1.app/Contents/MacOS/factorio')).resolve()
    read_data=executable.parent.parent/'data'
    if not read_data.is_dir():read_data=executable.parent.parent.parent/'data'
    workspace=Path(tempfile.mkdtemp(prefix='fp-flux-repro-',dir='/private/tmp'))
    mods=workspace/'mods';mods.mkdir()
    shutil.copy2(args.archive,mods/args.archive.name)
    probe=mods/'factoryplanner-test';probe.mkdir()
    (probe/'info.json').write_text(json.dumps({'name':'factoryplanner-test','version':'2.1.0','title':'Flow reproduction','author':'test','factorio_version':'2.1','dependencies':['factoryplanner','space-age']}))
    shutil.copy2(HERE/('qualite.lua' if args.quality else 'runner.lua'),probe/'runner.lua')
    (probe/'exchange.lua').write_text('return '+json.dumps((args.plan or HERE/('plan-qualite-2.txt' if args.quality=='second' else 'plan-qualite.txt' if args.quality else 'plan.txt')).read_text().strip())+'\n')
    (probe/'options.lua').write_text('return {benchmark=true,graphics='+str(bool(args.graphics)).lower()+',variant='+json.dumps(args.graphics or '')+',custom_plan='+str(bool(args.plan and not args.quality)).lower()+',max_quality='+json.dumps(args.max_quality)+'}\n')
    (mods/'mod-list.json').write_text(json.dumps({'mods':[{'name':name,'enabled':True} for name in ['base','quality','recycler','space-age','elevated-rails','factoryplanner','factoryplanner-test']]}))
    userdata=workspace/'user-data';userdata.mkdir()
    config=workspace/'config.ini'
    config.write_text(f'[path]\nread-data={read_data}\nwrite-data={userdata}\n[general]\nlocale={args.locale}\n[other]\nhide-achievement-popups=true\n')
    command=[str(executable),'-c',str(config),'--mod-directory',str(mods),'--disable-audio','--benchmark-graphics' if args.graphics else '--benchmark',str(ROOT/'tests/test.zip'),'--benchmark-ticks','40' if args.graphics else '1']
    if args.graphics:command+=['--window-size','1920x1080']
    result=subprocess.run(command,text=True,capture_output=True,timeout=180)
    text=result.stdout+result.stderr;(workspace/'factorio.log').write_text(text)
    marker='FP_QUALITY_REPRO_PASS' if args.quality else 'FP_FLOW_REPRO_PASS'
    if result.returncode or marker not in text or 'Error while running event' in text:
        raise RuntimeError(f'Reproduction failed. Log: {workspace/"factorio.log"}\n'+'\n'.join(text.splitlines()[-25:]))
    records=[json.loads(line) for line in re.findall((r'FP_QUALITY_REPRO (\{[^\n]+\})' if args.quality else r'FP_FLOW_REPRO (\{[^\n]+\})'),text)]
    seen=set()
    for rec in records:
        key=(rec['variant'],rec['sample'],rec.get('stage','after'))
        if key in seen:raise RuntimeError('Duplicate observation: '+str(key))
        seen.add(key)
    (workspace/'observations.json').write_text(json.dumps(records,indent=2,ensure_ascii=False)+'\n')
    if args.quality:
        lines=['# Reproduction des surplus de qualité','',
            ('Méthode : un import, capture graphique native.' if args.graphics else 'Méthode : export fourni importé à neuf, trois répétitions par variante ; mêmes prototypes officiels et mêmes recherches débloquées. Les observations du témoin utilisent ensuite la même usine pour construire un contrôle de faisabilité.')+' Aucune durée de performance n’est mesurée.', '',
            '| Variante | Répétition | Statut | Objectif calculé / demandé |', '| --- | ---: | --- | ---: |']
        for rec in records:lines.append(f'| {rec["variant"]} | {rec["sample"]} | {rec["status"]} | {rec["target"]:.6g} / {rec["expected"]:.6g} |')
        lines+=['',f'Qualité maximale : `{args.max_quality}`.',f'Archive : `{args.archive}`.',f'Preuves : `{workspace}`.']
        (workspace/'rapport.md').write_text('\n'.join(lines)+'\n')
        print((workspace/'rapport.md').read_text())
        return
    groups={}
    for rec in records:
        if rec['stage']=='after':groups.setdefault(rec['variant'],[]).append(rec)
    lines=['# Reproduction des contraintes de sous-usines','',
        'Méthode : export fourni réimporté à neuf pour chaque action, trois répétitions par variante dans un processus Factorio isolé. Les actions passent par les gestionnaires réels de l’interface. Les observations sont identifiées par variante, répétition et étape ; les étapes intermédiaires ne sont pas comptées comme des répétitions supplémentaires. Une exécution graphique ne comporte qu’un import et ne mesure pas les performances.', '',
        '| Action | Résultats finaux | Objectif calculé / demandé | Entrée locale d’engrenages | Sortie d’engrenages du bloc moteurs | Import global d’engrenages |',
        '| --- | --- | ---: | ---: | ---: | ---: |']
    for variant,group in groups.items():
        rec=group[0]
        assert len({(x['status'],x['target']) for x in group})==1
        lines.append(f'| {variant} | {rec["status"]} ({len(group)}/{len(group)}) | {rec["target"]:.6g} / {rec["expected"]:.6g} | '
            f'{rec["inputs"].get("iron-gear-wheel",0):.6g} | {rec["provider_gear_output"]:.6g} | {rec["global_gear_input"]:.6g} |')
    lines+=['',f'Qualité maximale : `{args.max_quality}`.',f'Archive : `{args.archive}`.',f'SHA-256 : `{hashlib.sha256(args.archive.read_bytes()).hexdigest()}`.',f'Preuves : `{workspace}`.']
    (workspace/'rapport.md').write_text('\n'.join(lines)+'\n')
    print((workspace/'rapport.md').read_text())
if __name__=='__main__':main()
