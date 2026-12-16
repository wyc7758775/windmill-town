# 把 scene.json 拆成：meta.json（节点/材质/贴图信息）+ geo/N.bin（float32 属性 + uint32 索引）+ tex/N.png
import json,base64,sys,os,struct
src,out=sys.argv[1],sys.argv[2]
d=json.load(open(src))
os.makedirs(out+'/geo',exist_ok=True);os.makedirs(out+'/tex',exist_ok=True)
for i,t in enumerate(d['textures']):
    if t['url']:
        open(f"{out}/tex/{i}.png",'wb').write(base64.b64decode(t['url'].split(',',1)[1]))
    t['url']=bool(t['url'])
for i,g in enumerate(d['geoms']):
    with open(f"{out}/geo/{i}.bin",'wb') as f:
        layout={}
        for k,a in g['attrs'].items():
            raw=base64.b64decode(a['data']);layout[k]=[f.tell(),len(raw)//4,a['size']];f.write(raw)
        if g['index']:
            raw=base64.b64decode(g['index']);layout['__index']=[f.tell(),len(raw)//4,1];f.write(raw)
    g['layout']=layout;del g['attrs'];g.pop('index',None)
for n in d['nodes']:
    for k in ('inst','instColor'):
        if k in n:
            raw=base64.b64decode(n[k]);n[k]=list(struct.unpack(f'{len(raw)//4}f',raw))
json.dump(d,open(out+'/meta.json','w'))
print('ok')
