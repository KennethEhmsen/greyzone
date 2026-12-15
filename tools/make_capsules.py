from PIL import Image, ImageDraw, ImageFont, ImageFilter
src = Image.open('square.png').convert('RGB')
art = src.crop((0, 110, 1600, 640))   # sky, skyline and smoke
FONT = '/usr/share/fonts/opentype/inter/InterDisplay-Black.otf'
import os
if not os.path.exists(FONT):
    FONT = '/usr/share/fonts/opentype/inter/InterDisplay-Bold.otf'
def cover(img, w, h):
    s = max(w / img.width, h / img.height)
    r = img.resize((int(img.width * s + 0.5), int(img.height * s + 0.5)), Image.LANCZOS)
    x = (r.width - w) // 2; y = (r.height - h) // 2
    return r.crop((x, y, x + w, y + h))
def make(name, w, h, title_frac, pos='bottom', sub=True):
    base = cover(art if w / h > 1.1 else src.crop((380, 60, 1240, 900)), w, h)
    # darken towards the text
    grad = Image.new('L', (1, 256))
    for i in range(256):
        grad.putpixel((0, i), int(i * 0.85) if pos == 'bottom' else int((255 - i) * 0.85))
    grad = grad.resize((w, h))
    black = Image.new('RGB', (w, h), (12, 10, 9))
    base = Image.composite(black, base, grad)
    d = ImageDraw.Draw(base)
    size = int(h * title_frac)
    f = ImageFont.truetype(FONT, size)
    text = 'GREY ZONE'
    while d.textlength(text, font=f) > w * 0.9:
        size -= 2; f = ImageFont.truetype(FONT, size)
    tw = d.textlength(text, font=f)
    ty = int(h * 0.62) if pos == 'bottom' else int(h * 0.08)
    if h > w: ty = int(h * 0.70)
    d.text(((w - tw) / 2, ty), text, font=f, fill=(232, 226, 205))
    if sub and h >= 170:
        fs = ImageFont.truetype('/usr/share/fonts/opentype/inter/Inter-SemiBold.otf', max(12, int(size * 0.22)))
        st = 'TACTICAL SHOOTER  ·  FPV DRONES  ·  CO-OP'
        sw = d.textlength(st, font=fs)
        d.text(((w - sw) / 2, ty + size * 1.15), st, font=fs, fill=(217, 164, 65))
    base.save('docs/store/%s_%dx%d.png' % (name, w, h))
make('header', 920, 430, 0.22)
make('small', 462, 174, 0.30, sub=False)
make('main', 1232, 706, 0.18)
make('vertical', 748, 896, 0.13)
make('library', 600, 900, 0.12)
print('ok')
