import json,struct,sys
for f in sys.argv[1:]:
    b=open(f,'rb').read(); l=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+l])
    print(f, [ (n['name'], [round(x,3) for x in n.get('translation',[])]) for n in j['nodes']][:14], 'mats',[m['name'] for m in j.get('materials',[])][:8], 'imgs',len(j.get('images',[])))
