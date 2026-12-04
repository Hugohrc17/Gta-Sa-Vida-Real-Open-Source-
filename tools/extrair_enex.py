import glob,re,json,sys
raiz=sys.argv[1]
ext=[];inte={}
for f in glob.glob(raiz+'/**/*.ipl',recursive=True):
    sec=None
    for l in open(f,errors='ignore'):
        l=l.strip()
        if l.lower()=='enex': sec=1; continue
        if l.lower()=='end': sec=None; continue
        if sec and ',' in l:
            p=[x.strip().strip('"') for x in l.split(',')]
            if len(p)<14: continue
            try: v=[float(x) for x in p[:11]]; it=int(p[11]); fl=int(p[12])
            except: continue
            nome=p[13]
            r=dict(nome=nome,x=v[0],y=v[1],z=v[2],a=v[3],tx=v[7],ty=v[8],tz=v[9],ta=v[10],int=it,flags=fl,arq=f.split('maps')[-1])
            if it==0: ext.append(r)
            else: inte.setdefault(nome,[]).append(r)
pre=('LAHS','SFHS','VGHS','VGSH','SV','BDUP','BURHOUS','DESHOUS')
out=[]
for e in ext:
    if e['nome'].startswith(pre) and e['nome'] in inte:
        i=inte[e['nome']][0]
        out.append(dict(nome=e['nome'],ex=e['x'],ey=e['y'],ez=e['z'],ea=e['a'],sx=e['tx'],sy=e['ty'],sz=e['tz'],sa=e['ta'],
          int=i['int'],ix=i['tx'],iy=i['ty'],iz=i['tz'],ia=i['ta'],px=i['x'],py=i['y'],pz=i['z'],arq=e['arq']))
json.dump(out,open(sys.argv[2],'w'),indent=1)
print(len(out))
for o in out: print(o['nome'],round(o['ex']),round(o['ey']),'int',o['int'],o['arq'])
