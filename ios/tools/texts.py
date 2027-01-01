# texts.py : every text a player sees is in English in the code and has its Hebrew in Localizable.xcstrings, and nothing there is left over.
# It also writes the file again in Xcode's own form and order. Xcode itself leaves it alone (SWIFT_EMIT_LOC_STRINGS = NO): a build that changed it once broke the next pull
import glob, json, os, re, sys
app = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); bad = []
path = f'{app}/JerusalemCat/Localizable.xcstrings'; whole = json.load(open(path)); whole['strings'] = catalog = dict(sorted(whole['strings'].items(), key=lambda k: k[0].casefold()))
if '--check' not in sys.argv: text = json.dumps(whole, ensure_ascii=False, indent=2, separators=(',', ' : '))
if text != open(path).read(): open(path, 'w').write(text)   # only when it changed: three checks may run side by side   # --check only reads, for a gate that must not dirty the tree
code = {f: open(f).read() for f in glob.glob(f'{app}/JerusalemCat/**/*.swift', recursive=True)}
hebrew = re.compile('[\u0590-\u05ff]')
for f, s in code.items(): bad += [f'Hebrew in the code: {os.path.basename(f)}: {line.strip()[:90]}' for line in s.splitlines() if hebrew.search(line)]
marked = lambda s: re.sub(r'\\\((?:[^()"]|\((?:[^()]|\([^()]*\))*\)|"[^"]*")*\)', '%@', s)   # numbers inside a text become marks
literals = {m for s in code.values() for m in re.findall(r'"((?:[^"\\]|\\.)*)"', marked(s))} # every written string, with its numbers as marks
as_mark = lambda k: re.sub('%lld|%@', '%@', k)
places = {v for p in json.load(open(f'{app}/Data/City.json'))['courses'] for v in (p['name'], p['hint'], p['find'])}
for k, v in catalog.items():
    he = v.get('localizations', {}).get('he', {}).get('stringUnit', {}).get('value', '')
    if not hebrew.search(he): bad.append(f'no Hebrew: {k}')
    if re.findall('%lld|%@', k) != re.findall('%lld|%@', he): bad.append(f'the numbers differ: {k}')
    if as_mark(k) not in literals and k not in places: bad.append(f'not used: {k}')
bad += [f'a place without Hebrew: {k}' for k in places if k not in catalog]
shown = r'(?:Text|Button|Label|String\(localized:|accessibilityLabel|title:|number\([^,]+,|slider)\s*\(?\s*'
for f, s in code.items():
    for m in re.findall(shown + r'"((?:[^"\\]|\\.)*)"', marked(s)):
        if re.search('[A-Za-z]{2}', m.replace('%@', '')) and m not in map(as_mark, catalog): bad.append(f'not in the catalog: {m} ({os.path.basename(f)})')
# texts reached indirectly, through a field or a constant, are not seen above: the album's names, notes, hints and souvenirs
album = next((s for f, s in code.items() if f.endswith('World/Album.swift')), '')
indirect = re.findall(r'(?:name|note|hint|souvenir): "((?:[^"\\]|\\.)*)"', album)
indirect += re.findall(r'= "((?:[^"\\]|\\.)*)"', album.split('enum AlbumText')[-1]) if 'enum AlbumText' in album else []
bad += [f'not in the catalog (album): {m}' for m in indirect if re.search('[A-Za-z]{2}', m) and m not in catalog]
print('\n'.join(bad) or f'{len(catalog)} texts, each in English and Hebrew'); sys.exit(bool(bad))
