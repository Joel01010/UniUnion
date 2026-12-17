"""Draws the Play Store feature graphic (1024x500).

Usage: FLUTTER_ROOT=/path/to/flutter python3 make_feature_graphic.py OUT.png
Needs Pillow. Uses the Roboto font that ships with the Flutter SDK.
"""
import os, sys
from PIL import Image, ImageDraw, ImageFont

# Reuse glyph() from make_icons.py without running its main part.
_here = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(_here, 'make_icons.py')).read().split('out=sys.argv[1]')[0]
ns = {}
exec(_src, ns)
F = os.environ['FLUTTER_ROOT'] + '/bin/cache/artifacts/material_fonts/'
W,H=1024,500; S=4
img=Image.new('RGBA',(W*S,H*S),(239,45,45,255)); d=ImageDraw.Draw(img)
# soft darker band at the bottom for depth
for y in range(H*S):
    k=y/(H*S); col=(int(239-40*k),int(45-12*k),int(45-12*k),255)
    d.line([(0,y),(W*S,y)],fill=col)
g=ns['glyph'](300*S); img.alpha_composite(g,(60*S,100*S))
title=ImageFont.truetype(F+'Roboto-Bold.ttf',110*S)
sub=ImageFont.truetype(F+'Roboto-Medium.ttf',36*S)
d.text((380*S,150*S),'UniUnion',font=title,fill='white')
d.text((384*S,290*S),'Lend, find rooms and get lost',font=sub,fill='white')
d.text((384*S,338*S),'things back on campus',font=sub,fill='white')
img.resize((W,H),Image.LANCZOS).convert('RGB').save(sys.argv[1])
