"""Pasa las imágenes de luz CC0 de Poly Haven (paquete npm @pmndrs/assets) a EXR común.  python luz.py carpeta/hdri"""
import base64, re, sys, os, OpenEXR, numpy as np
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'luz')
for n in ('workshop', 'warehouse', 'park', 'sky', 'studio'):
    t = open(f'{sys.argv[1]}/{n}.exr.js').read(); raw = base64.b64decode(re.search(r'base64,([A-Za-z0-9+/=]+)', t).group(1)); open('/tmp/_l.exr', 'wb').write(raw)
    f = OpenEXR.File('/tmp/_l.exr'); ch = f.channels(); k = 'RGB' if 'RGB' in ch else 'RGBA' if 'RGBA' in ch else None
    a = ch[k].pixels[..., :3] if k else np.dstack([ch[c].pixels for c in 'RGB']); a = np.clip(a.astype('f4'), 0, 200)
    OpenEXR.File({'compression': OpenEXR.ZIP_COMPRESSION, 'type': OpenEXR.scanlineimage}, {'RGB': a.astype('f2')}).write(f'{out}/{n}.exr'); print(n, a.shape, a.mean(), a.max())
    p = (np.clip(a / (a + .6), 0, 1) ** .45 * 255).astype('u1'); from PIL import Image; Image.fromarray(p).save(f'/tmp/_{n}.png')
