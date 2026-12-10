# يرسم لوجو Shabana Store بنفس ستايل Radio: مربع كحلي + دايرة زجاج + شنطة فيها سهم تنزيل
from PIL import Image, ImageDraw, ImageFilter
import sys, os
S = 2048
def lerp(a, b, t): return tuple(int(a[i] + (b[i]-a[i])*t) for i in range(len(a)))
def logo():
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    # خلفية متدرجة
    grad = Image.new('RGBA', (S, S))
    gd = ImageDraw.Draw(grad)
    for y in range(S):
        gd.line([(0, y), (S, y)], fill=lerp((14, 48, 62, 255), (5, 16, 24, 255), y/S))
    mask = Image.new('L', (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle([16, 16, S-16, S-16], radius=380, fill=255)
    im.paste(grad, (0, 0), mask)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([16, 16, S-16, S-16], radius=380, outline=(255, 255, 255, 40), width=8)
    # توهج
    glow = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([424, 424, S-424, S-424], fill=(94, 214, 193, 70))
    im.alpha_composite(glow.filter(ImageFilter.GaussianBlur(160)))
    # دايرة زجاج
    c = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    cd = ImageDraw.Draw(c)
    cd.ellipse([424, 424, S-424, S-424], fill=(120, 170, 175, 70), outline=(255, 255, 255, 90), width=10)
    cd.ellipse([600, 470, S-600, 900], fill=(255, 255, 255, 28))
    im.alpha_composite(c)
    d = ImageDraw.Draw(im)
    teal, gold, green = (94, 214, 193, 255), (232, 199, 122, 255), (140, 200, 150, 255)
    # الشنطة
    pts = [(690, 960), (1358, 960), (1440, 1470), (608, 1470)]
    d.line(pts + [pts[0], pts[1]], fill=teal, width=58, joint='curve')
    for x, y in pts:
        d.ellipse([x-29, y-29, x+29, y+29], fill=teal)
    # يد الشنطة (عريضة)
    d.arc([800, 660, 1248, 1260], start=192, end=348, fill=green, width=50)
    for x in (820, 1228):
        d.ellipse([x-30, 930, x+30, 990], fill=green)
    # سهم التنزيل
    d.line([(1024, 1050), (1024, 1300)], fill=gold, width=60)
    d.polygon([(900, 1230), (1148, 1230), (1024, 1380)], fill=gold)
    # نقطة صغيرة زي الهلال
    d.ellipse([1290, 560, 1390, 660], fill=gold)
    return im
im = logo()
out = sys.argv[1]
os.makedirs(out, exist_ok=True)
im.resize((512, 512), Image.LANCZOS).save(f'{out}/logo.png')
