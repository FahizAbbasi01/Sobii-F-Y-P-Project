# Searches Wikimedia Commons for each query and saves candidate thumbnails + metadata.
import json, os, sys, urllib.request, urllib.parse
from PIL import Image, ImageDraw
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
UA = {'User-Agent': 'DeviceTrustFYP/1.0 (student project; image licensing check)'}
def get(url):
    return urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=40).read()
Q = json.load(open(os.path.join(os.path.dirname(__file__), 'queries.json')))
allc = {}
for key, q in Q.items():
    params = dict(action='query', format='json', generator='search', gsrnamespace=6, gsrsearch=f'{q} filetype:bitmap',
                  gsrlimit=12, prop='imageinfo', iiprop='url|size|mime|extmetadata', iiurlwidth=320)
    try:
        data = json.loads(get('https://commons.wikimedia.org/w/api.php?' + urllib.parse.urlencode(params)))
    except Exception as e:
        print(key, 'ERR', e); continue
    pages = sorted((data.get('query') or {}).get('pages', {}).values(), key=lambda p: p.get('index', 99))
    cands = []
    for p in pages:
        ii = (p.get('imageinfo') or [{}])[0]
        if ii.get('mime') not in ('image/jpeg', 'image/png', 'image/webp'): continue
        md = ii.get('extmetadata', {})
        cands.append({'title': p['title'], 'thumb': ii.get('thumburl'), 'url': ii.get('url'), 'w': ii.get('width'), 'h': ii.get('height'),
                      'license': md.get('LicenseShortName', {}).get('value'), 'artist': md.get('Artist', {}).get('value'),
                      'descurl': ii.get('descriptionurl')})
    cands = cands[:10]
    allc[key] = cands
    # contact sheet
    tiles = []
    for i, c in enumerate(cands):
        try:
            fn = os.path.join(OUT, f'{key}_{i}.jpg')
            open(fn, 'wb').write(get(c['thumb']))
            im = Image.open(fn).convert('RGB'); im.thumbnail((240, 240))
            t = Image.new('RGB', (250, 280), 'white'); t.paste(im, ((250 - im.width) // 2, 5))
            ImageDraw.Draw(t).text((5, 250), f'{i}: {c["title"][5:40]}', fill='black')
            tiles.append(t); os.remove(fn)
        except Exception as e:
            print(key, i, 'thumb err', e)
    if tiles:
        sheet = Image.new('RGB', (250 * 5, 280 * ((len(tiles) + 4) // 5)), 'white')
        for i, t in enumerate(tiles): sheet.paste(t, ((i % 5) * 250, (i // 5) * 280))
        sheet.save(os.path.join(OUT, f'sheet_{key}.jpg'), quality=80)
    print(key, len(cands))
json.dump(allc, open(os.path.join(OUT, 'candidates.json'), 'w'), indent=1)
