# Finds freely licensed photos on Wikimedia Commons for each product.
# Strategy: find the product's Commons category (most precise), list its files; fall back to text search.
import json, os, sys, time, urllib.request, urllib.parse, urllib.error
from PIL import Image, ImageDraw
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
UA = {'User-Agent': 'DeviceTrustFYP/1.0 (https://github.com/FahizAbbasi01/Sobii-F-Y-P-Project; student project)'}
API = 'https://commons.wikimedia.org/w/api.php?'

def get(url, tries=5):
    for i in range(tries):
        try:
            time.sleep(0.6)
            return urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=40).read()
        except urllib.error.HTTPError as e:
            if e.code in (429, 503): time.sleep(5 * (i + 1)); continue
            raise
        except Exception:
            time.sleep(3)
    raise RuntimeError('gave up ' + url)

def api(**p):
    p['format'] = 'json'
    return json.loads(get(API + urllib.parse.urlencode(p)))

II = dict(prop='imageinfo', iiprop='url|size|mime|extmetadata', iiurlwidth=330)
def files_from(d):
    pages = sorted((d.get('query') or {}).get('pages', {}).values(), key=lambda p: p.get('index', 99))
    out = []
    for p in pages:
        ii = (p.get('imageinfo') or [{}])[0]
        if ii.get('mime') not in ('image/jpeg', 'image/png', 'image/webp'): continue
        md = ii.get('extmetadata', {})
        out.append({'title': p['title'], 'thumb': ii.get('thumburl'), 'w': ii.get('width'), 'h': ii.get('height'),
                    'license': md.get('LicenseShortName', {}).get('value'), 'descurl': ii.get('descriptionurl')})
    return out

Q = json.load(open(os.path.join(os.path.dirname(__file__), 'queries.json')))
allc = {}
for key, q in Q.items():
    try:
        cands, cat = [], None
        cs = api(action='query', list='search', srnamespace=14, srsearch=q, srlimit=5)
        words = [w.lower() for w in q.replace('(', '').replace(')', '').split()]
        for r in cs['query']['search']:
            t = r['title'].lower()
            if all(w in t for w in words) and 'taken with' not in t:
                cat = r['title']; break
        if cat:
            cands = files_from(api(action='query', generator='categorymembers', gcmtitle=cat, gcmtype='file', gcmlimit=15, **II))
        if len(cands) < 6:
            more = files_from(api(action='query', generator='search', gsrnamespace=6, gsrsearch=f'"{q}"', gsrlimit=12, **II))
            seen = {c['title'] for c in cands}
            cands += [c for c in more if c['title'] not in seen]
        cands = cands[:15]
        for c in cands: c['category'] = cat
        allc[key] = cands
        tiles = []
        for i, c in enumerate(cands):
            try:
                from io import BytesIO
                im = Image.open(BytesIO(get(c['thumb']))).convert('RGB'); im.thumbnail((240, 240))
                t = Image.new('RGB', (250, 280), 'white'); t.paste(im, ((250 - im.width) // 2, 5))
                ImageDraw.Draw(t).text((5, 250), f'{i}: {c["title"][5:42]}', fill='black')
                tiles.append(t)
            except Exception as e:
                print(key, i, 'thumb err', e)
        if tiles:
            sheet = Image.new('RGB', (250 * 5, 280 * ((len(tiles) + 4) // 5)), 'white')
            for i, t in enumerate(tiles): sheet.paste(t, ((i % 5) * 250, (i // 5) * 280))
            sheet.save(os.path.join(OUT, f'sheet_{key}.jpg'), quality=80)
        print(key, cat, len(cands), flush=True)
    except Exception as e:
        print(key, 'FAILED', e, flush=True)
    json.dump(allc, open(os.path.join(OUT, 'candidates.json'), 'w'), indent=1)
