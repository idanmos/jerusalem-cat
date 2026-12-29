"""Adds the map of a new area to the main map files, without repeats:  merge.py valley"""
import json,os,sys
src=sys.argv[1]
for f in sorted(os.listdir(src)):
  if not f.endswith('.json'):continue
  old=json.load(open(f)) if os.path.exists(f) else [];have={r['p']['id'] for r in old};new=[r for r in json.load(open(f'{src}/{f}')) if r['p']['id'] not in have]
  json.dump(old+new,open(f,'w'),default=str);print(f,len(old),'+',len(new))
