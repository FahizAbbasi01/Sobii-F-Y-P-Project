# Downloads the chosen Commons files (picks.json), makes square 800px product photos and writes credits.
import json, os, sys, urllib.request, urllib.parse, re, html
from PIL import Image, ImageFilter, ImageEnhance
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True)
UA = {'User-Agent': 'DeviceTrustFYP/1.0 (https://github.com/FahizAbbasi01/Sobii-F-Y-P-Project; student project)'}
import time, urllib.error
def get(url, tries=6):
    for i in range(tries):
        try:
            time.sleep(1.5)
            return urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60).read()
        except urllib.error.HTTPError as e:
            if e.code in (429, 503): time.sleep(10 * (i + 1)); continue
            raise
        except Exception:
            time.sleep(5)
    raise RuntimeError('gave up ' + url)  # standard thumb sizes only
picks = json.load(open(os.path.join(os.path.dirname(__file__), 'picks.json')))
credits = []
for key, p in picks.items():
  try:
    title = p['title']; crop = p.get('crop')  # optional [l,t,r,b] fractions
    params = dict(action='query', format='json', titles=title, prop='imageinfo', iiprop='url|extmetadata', iiurlwidth=960)
    d = json.loads(get('https://commons.wikimedia.org/w/api.php?' + urllib.parse.urlencode(params)))
    ii = list(d['query']['pages'].values())[0]['imageinfo'][0]
    raw = get(ii['thumburl'])
    fn = os.path.join(OUT, 'tmp'); open(fn, 'wb').write(raw)
    im = Image.open(fn).convert('RGB')
    if crop:
        W, H = im.size; im = im.crop((int(crop[0]*W), int(crop[1]*H), int(crop[2]*W), int(crop[3]*H)))
    # pad to square on white-ish background, max 800
    # square canvas: soft blurred copy of the photo behind it, so nothing is cropped
    s = max(im.size)
    bg = ImageEnhance.Brightness(im.resize((s, s)).filter(ImageFilter.GaussianBlur(s // 18))).enhance(1.08)
    bg.paste(im, ((s - im.width) // 2, (s - im.height) // 2))
    bg = bg.resize((min(800, s), min(800, s)), Image.LANCZOS)
    bg.save(os.path.join(OUT, f'{key}.jpg'), quality=82, optimize=True, progressive=True)
    md = ii.get('extmetadata', {})
    strip = lambda v: html.unescape(re.sub('<[^>]+>', '', v or '')).strip()
    credits.append({'file': f'{key}.jpg', 'source': ii['descriptionurl'], 'author': strip(md.get('Artist', {}).get('value')),
                    'license': strip(md.get('LicenseShortName', {}).get('value'))})
    print(key, 'ok', flush=True)
  except Exception as e:
    print(key, 'FAILED', e, flush=True)
if os.path.exists(os.path.join(OUT, 'tmp')): os.remove(os.path.join(OUT, 'tmp'))
json.dump(credits, open(os.path.join(OUT, 'credits.json'), 'w'), indent=1)
