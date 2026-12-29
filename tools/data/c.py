import sys,json,urllib.request,urllib.parse,concurrent.futures as f
UA={'User-Agent':'game-reference/1.0'}
def j(p): return json.load(urllib.request.urlopen(urllib.request.Request('https://commons.wikimedia.org/w/api.php?'+urllib.parse.urlencode({**p,'format':'json'}),headers=UA),timeout=40))
Q={'shuk':'Mahane Yehuda market covered street','roofs':'Jerusalem rooftops solar water heaters','nahlaot':'Nahlaot Jerusalem alley houses','walls':'Jerusalem ramparts walk Old City wall','quarter':'Jewish Quarter Jerusalem rooftops panorama','bridge':'Chords Bridge Jerusalem light rail'}
n=0;import time
for k,q in Q.items():
  time.sleep(4)
  r=j({'action':'query','generator':'search','gsrsearch':q+' filetype:bitmap','gsrnamespace':6,'gsrlimit':4,'prop':'imageinfo','iiprop':'url|extmetadata','iiurlwidth':640})
  for i,p in enumerate(sorted(r['query']['pages'].values(),key=lambda p:p['index'])):
    ii=p['imageinfo'][0]
    time.sleep(1.5)
    try:
      open(f'{k}{i}.jpg','wb').write(urllib.request.urlopen(urllib.request.Request(ii['thumburl'],headers=UA),timeout=40).read()); print(k,i,p['title'],ii['extmetadata'].get('LicenseShortName',{}).get('value'))
    except Exception as e: print(k,i,e)
