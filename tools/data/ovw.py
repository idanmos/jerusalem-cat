import sys,json,os,pyarrow.dataset as ds,pyarrow.compute as pc,pyarrow.fs as fs,shapely
rel,theme,typ=sys.argv[1:4];s3=fs.S3FileSystem(anonymous=True,region='us-west-2',proxy_options=os.environ['HTTPS_PROXY'],tls_ca_file_path='/root/.ccr/ca-bundle.crt') if 'tls_ca_file_path' in fs.S3FileSystem.__init__.__doc__ or 1 else None
X0,Y0,X1,Y1=35.165,31.750,35.262,31.815
d=ds.dataset(f'overturemaps-us-west-2/{rel}theme={theme}/type={typ}/',filesystem=s3)
f=(pc.field('bbox','xmin')<X1)&(pc.field('bbox','xmax')>X0)&(pc.field('bbox','ymin')<Y1)&(pc.field('bbox','ymax')>Y0)
cols=[c for c in ['id','geometry','names','height','num_floors','class','subtype','roof_shape','sources'] if c in d.schema.names]
t=d.to_table(filter=f,columns=cols);out=[]
for r in t.to_pylist():
  g=shapely.from_wkb(r.pop('geometry'));r['src']=(r.pop('sources') or [{}])[0].get('dataset');r['names']=(r.get('names') or {}).get('primary');out.append({'p':r,'g':shapely.geometry.mapping(g)})
json.dump(out,open('wide_'+typ+'.json','w'),default=str);print(typ,len(out))
