from PIL import Image, ImageDraw, ImageFont, ImageFilter
import sys, math, random
random.seed(2)
F = "/usr/share/fonts/opentype/inter/Inter-Black.otf"
def bg(W, H, sky=((40,140,255),(150,215,255)), ground=(70,200,60), gy=0.78, rays=True, night=False):
    im = Image.new("RGBA", (W, H)); d = ImageDraw.Draw(im)
    for y in range(H):
        t = y / H; c = tuple(int(sky[0][i]*(1-t) + sky[1][i]*t) for i in range(3)); d.line([(0,y),(W,y)], fill=c+(255,))
    if rays:
        ov = Image.new("RGBA", (W, H), (0,0,0,0)); od = ImageDraw.Draw(ov); cx, cy = W/2, H*0.45; R = W*1.5
        for i in range(0, 24, 2):
            a0, a1 = i/24*2*math.pi, (i+1)/24*2*math.pi
            od.polygon([(cx,cy),(cx+R*math.cos(a0),cy+R*math.sin(a0)),(cx+R*math.cos(a1),cy+R*math.sin(a1))], fill=(255,255,255,40 if not night else 22))
        im.alpha_composite(ov)
    if not night:
        cl = Image.new("RGBA", (W, H), (0,0,0,0)); cd = ImageDraw.Draw(cl)
        for (x, y, s) in [(0.12,0.2,1),(0.82,0.16,1.2),(0.55,0.1,0.7)]:
            for dx, dy, r in [(0,0,1),(0.9,0.2,0.8),(-0.9,0.25,0.7),(0.3,-0.4,0.75)]:
                R = r*s*W*0.05; X = x*W + dx*s*W*0.05; Y = y*H + dy*s*W*0.05
                cd.ellipse((X-R, Y-R, X+R, Y+R), fill=(255,255,255,235))
        im.alpha_composite(cl)
    if ground:
        gd = ImageDraw.Draw(im); top = int(H*gy)
        gd.ellipse((-W*0.3, top, W*1.3, top + H*0.9), fill=ground+(255,))
        gd.ellipse((-W*0.3, top + H*0.05, W*1.3, top + H), fill=tuple(int(c*0.85) for c in ground)+(255,))
    return im
def sparkle(im, x, y, r, col=(255,255,255)):
    d = ImageDraw.Draw(im)
    d.polygon([(x, y-r), (x+r*0.22, y-r*0.22), (x+r, y), (x+r*0.22, y+r*0.22), (x, y+r), (x-r*0.22, y+r*0.22), (x-r, y), (x-r*0.22, y-r*0.22)], fill=col+(255,))
def text(im, s, size, x, y, fill, angle=0, anchor="mm", stroke=None, grad=None):
    f = ImageFont.truetype(F, size); sw = stroke or max(5, size // 8)
    tmp = ImageDraw.Draw(im); bb = tmp.textbbox((0,0), s, font=f, stroke_width=sw)
    w, h = bb[2]-bb[0] + sw*4, bb[3]-bb[1] + sw*4
    L = Image.new("RGBA", (w, h), (0,0,0,0)); d = ImageDraw.Draw(L); o = (sw*2 - bb[0], sw*2 - bb[1])
    d.text((o[0]+size*0.04, o[1]+size*0.08), s, font=f, fill=(0,0,0,255), stroke_width=sw, stroke_fill=(0,0,0,255))
    d.text(o, s, font=f, fill=(0,0,0,255), stroke_width=sw, stroke_fill=(0,0,0,255))
    if grad:
        mask = Image.new("L", (w, h), 0); ImageDraw.Draw(mask).text(o, s, font=f, fill=255)
        G = Image.new("RGBA", (w, h)); gd = ImageDraw.Draw(G)
        for xx in range(w):
            t = xx / w * (len(grad)-1); i = min(int(t), len(grad)-2); u = t - i
            gd.line([(xx,0),(xx,h)], fill=tuple(int(grad[i][k]*(1-u)+grad[i+1][k]*u) for k in range(3))+(255,))
        L.paste(G, (0,0), mask)
        hi = Image.new("L", (w, h), 0); ImageDraw.Draw(hi).text((o[0], o[1]-size*0.03), s, font=f, fill=70)
    else:
        d.text(o, s, font=f, fill=fill+(255,))
    L = L.rotate(angle, resample=Image.BICUBIC, expand=True)
    px = int(x - L.width/2) if anchor == "mm" else int(x); py = int(y - L.height/2)
    im.alpha_composite(L, (max(px, -L.width), py) if px >= 0 else (0, py)) if px >= 0 else im.alpha_composite(L.crop((-px, 0, L.width, L.height)), (0, py))
def arrow(im, p0, p1, bend, width, col=(235,30,30)):
    W = im.width; d = ImageDraw.Draw(im)
    (x0, y0), (x1, y1) = p0, p1; mx, my = (x0+x1)/2, (y0+y1)/2; nx, ny = -(y1-y0), (x1-x0); L = math.hypot(nx, ny)
    cx, cy = mx + nx/L*bend, my + ny/L*bend
    pts = [((1-t)**2*x0 + 2*(1-t)*t*cx + t*t*x1, (1-t)**2*y0 + 2*(1-t)*t*cy + t*t*y1) for t in [i/40 for i in range(41)]]
    end = pts[-6]; ax, ay = x1 - end[0], y1 - end[1]; al = math.hypot(ax, ay); ax, ay = ax/al, ay/al
    hw = width*1.5; tip = (x1 + ax*width*0.6, y1 + ay*width*0.6); base = (end[0], end[1])
    head = [tip, (base[0] - ay*hw, base[1] + ax*hw), (base[0] + ay*hw, base[1] - ax*hw)]
    for c, wd, hh in [((0,0,0), width + width*0.55, 1.25), (col, width, 1.0)]:
        d.line(pts[:-5], fill=c+(255,), width=int(wd), joint="curve")
        for p in (pts[0],): d.ellipse((p[0]-wd/2, p[1]-wd/2, p[0]+wd/2, p[1]+wd/2), fill=c+(255,))
        cxh = sum(q[0] for q in head)/3; cyh = sum(q[1] for q in head)/3
        d.polygon([(cxh + (q[0]-cxh)*hh, cyh + (q[1]-cyh)*hh) for q in head], fill=c+(255,))
