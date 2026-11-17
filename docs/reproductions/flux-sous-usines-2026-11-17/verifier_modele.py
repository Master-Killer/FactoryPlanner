#!/usr/bin/env python3
"""Check a finite objective bound and a feasible witness against the original captured LP."""
import json,sys,math
from pathlib import Path
folder=Path(sys.argv[1])
if (folder/'user-data').is_dir():folder=folder/'user-data/script-output/quality'
original=sys.argv[2] if len(sys.argv)>2 else 'witness-original'
projected=sys.argv[3] if len(sys.argv)>3 else 'witness-projected'
model=json.loads((folder/(original+'-model.json')).read_text())
result=json.loads((folder/(projected+'-result.json')).read_text())
floors=json.loads((folder/(projected+'-floors.json')).read_text())
A,b,c=model['matrix'],model['solution'],model['objective']
cols=model['cols'];rows=model['rows'];names={v:k for k,v in cols.items()}
# The minimization objective can only improve through finitely bounded columns.
bound=0; rewarded=[]
for j,cost in enumerate(c):
    if cost>=0:continue
    bounds=[b[i]/A[j][i] for i in range(len(b)) if A[j][i]>0 and b[i]>=0 and all(col[i]>=0 for col in A)]
    assert bounds, names[j+1]
    limit=min(bounds);assert math.isfinite(limit)
    bound+=cost*limit;rewarded.append(names[j+1])
assert result['status']=='solved'
x=[0.0]*len(c)
for name,index in cols.items():
    parts=name.split(';')
    if parts[0]=='line':x[index-1]=result['line_result_map'].get(parts[1],{}).get('machine_amount',0)
    elif parts[0]=='transfer':
        _,floor,item,direction=parts
        x[index-1]=floors[floor]['ingredients' if direction=='in' else 'products'].get(item,0)
    elif parts[0]=='item' and parts[-1]=='output':
        x[index-1]=result['products'].get(parts[1],0)
if '--adjust-mining' in sys.argv:
    source=json.loads((folder/(projected+'-model.json')).read_text())
    target_row=rows['item;item/iron-ore']-1
    source_row=source['rows']['item;item/iron-ore']-1
    for name,index in cols.items():
        if name.startswith('line;') and A[index-1][target_row]>0:
            x[index-1]*=source['matrix'][source['cols'][name]-1][source_row]/A[index-1][target_row]
# Set each permitted external import/export from the original conservation row.
for name,i in rows.items():
    if not name.startswith('item;'):continue
    key=name[5:]
    if '@' in key.split('/',1)[0] and not key.startswith(('item@','fluid@','entity@')):continue
    residual=sum(col[i-1]*value for col,value in zip(A,x))-b[i-1]
    if abs(residual)<1e-10:continue
    direction='export' if residual>0 else 'import'
    index=cols.get('item;'+key+';'+direction)
    if index:x[index-1]+=-residual/A[index-1][i-1]
errors=[]
for name,index in rows.items():
    terms=[col[index-1]*value for col,value in zip(A,x)]
    error=abs(sum(terms)-b[index-1])/max(1,abs(b[index-1]),sum(abs(v) for v in terms))
    errors.append(error)
    assert error<1e-8,(name,error)
assert min(x)>=-1e-8 and all(math.isfinite(v) for v in x)
print('# Contrôle indépendant du modèle initial\n')
method=('témoin issu du même plan avec modules, quantité de foreuses ajustée à la production normale et échanges externes reconstruits' if '--adjust-mining' in sys.argv else 'valeurs de recettes et échanges issus du calcul projeté, sorties libres reconstruites')
print('Méthode : vérification de toutes les égalités de la matrice originale, avant toute simplification ; '+method+'. Aucun échantillonnage de contraintes.\n')
print(f'- {len(b)} égalités et {len(c)} variables vérifiées ; toutes les variables sont positives ou nulles.')
print(f'- Erreur relative maximale de conservation : {max(errors):.3g} (seuil : 1e-8).')
print(f'- Objectif de minimisation borné inférieurement par {bound:.8g} ; {len(rewarded)} variable récompensée, avec borne explicite.')
print('- Conclusion : le modèle initial possède une solution admissible et un objectif borné. Le statut « non bornée » est erroné pour ce modèle.')
