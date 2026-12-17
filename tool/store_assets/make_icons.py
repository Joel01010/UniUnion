"""Draws the UniUnion app icons.

Usage: python3 make_icons.py OUT_DIR
Writes play-icon-512.png and res/mipmap-*/, res/drawable-*/ for Android.
Needs Pillow.
"""
import sys, os
from PIL import Image, ImageDraw
RED=(239,45,45,255); WHITE=(255,255,255,255)
def glyph(size, scale=1.0):
    """White 'union' mark on transparent canvas: a U whose arms are two people."""
    S=size; img=Image.new('RGBA',(S,S),(0,0,0,0)); d=ImageDraw.Draw(img)
    c=S/2; w=S*0.50*scale            # overall glyph width
    t=S*0.115*scale                  # stroke thickness
    top=c-w*0.30; bottom=c+w*0.46
    left=c-w/2; right=c+w/2
    r=w/2                             # bowl radius (outer)
    # arms
    d.rectangle([left, top, left+t, bottom-r], fill=WHITE)
    d.rectangle([right-t, top, right, bottom-r], fill=WHITE)
    # bowl: outer half circle minus inner half circle
    bowl=Image.new('L',(S,S),0); bd=ImageDraw.Draw(bowl)
    bd.pieslice([left, bottom-2*r, right, bottom], 0, 180, fill=255)
    bd.pieslice([left+t, bottom-2*r+t, right-t, bottom-t], 0, 180, fill=0)
    bd.rectangle([left, bottom-r-1, right, bottom-r+1], fill=0)
    img.paste(WHITE, (0,0), bowl)
    d.rectangle([left, bottom-r-2, left+t, bottom-r+2], fill=WHITE)
    d.rectangle([right-t, bottom-r-2, right, bottom-r+2], fill=WHITE)
    # heads
    hr=t*0.62; gap=t*0.45
    for x in (left+t/2, right-t/2):
        d.ellipse([x-hr, top-gap-2*hr, x+hr, top-gap], fill=WHITE)
    # centre the mark on the canvas
    bb=img.getbbox(); out=Image.new('RGBA',(S,S),(0,0,0,0))
    out.paste(img.crop(bb), (int((S-(bb[2]-bb[0]))/2), int((S-(bb[3]-bb[1]))/2)))
    return out
def square(size, rounded=False):
    big=size*4
    bg=Image.new('RGBA',(big,big),(0,0,0,0)); d=ImageDraw.Draw(bg)
    if rounded: d.rounded_rectangle([0,0,big-1,big-1], radius=big*0.22, fill=RED)
    else: d.rectangle([0,0,big,big], fill=RED)
    bg.alpha_composite(glyph(big))
    return bg.resize((size,size), Image.LANCZOS)
out=sys.argv[1]
os.makedirs(out, exist_ok=True)
square(512).convert('RGB').save(f'{out}/play-icon-512.png')
for name,px in [('mdpi',48),('hdpi',72),('xhdpi',96),('xxhdpi',144),('xxxhdpi',192)]:
    os.makedirs(f'{out}/res/mipmap-{name}',exist_ok=True)
    square(px, rounded=True).save(f'{out}/res/mipmap-{name}/ic_launcher.png')
    fg_px=px*108//48
    big=fg_px*4
    fg=glyph(big, scale=0.78)  # mark stays inside the 66dp safe zone
    fg=fg.resize((fg_px,fg_px), Image.LANCZOS)
    os.makedirs(f'{out}/res/drawable-{name}',exist_ok=True)
    fg.save(f'{out}/res/drawable-{name}/ic_launcher_foreground.png')
