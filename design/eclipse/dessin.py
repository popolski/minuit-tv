"""Dessine les images de l'icône « Éclipse » : écrit des pages HTML (SVG) à photographier avec Chrome sans fenêtre,
fond transparent. Placer GeistTitre-Bold.ttf à côté. Les PNG obtenus sont dans ce dossier."""
defs='''<radialGradient id="a0" cx=".5" cy=".45" r=".8"><stop offset="0" stop-color="#1c2a55"/><stop offset=".55" stop-color="#0c1430"/><stop offset="1" stop-color="#050814"/></radialGradient>
<radialGradient id="a1"><stop offset=".5" stop-color="#ffd59a" stop-opacity=".42"/><stop offset=".75" stop-color="#8aa0ff" stop-opacity=".14"/><stop offset="1" stop-color="#8aa0ff" stop-opacity="0"/></radialGradient>
<linearGradient id="a2" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff"/><stop offset=".45" stop-color="#ffd08a"/><stop offset="1" stop-color="#b9783a"/></linearGradient>
<filter id="ab" x="-1" y="-1" width="3" height="3"><feGaussianBlur stdDeviation="30"/></filter><filter id="ac" x="-1" y="-1" width="3" height="3"><feGaussianBlur stdDeviation="12"/></filter><filter id="ad" x="-1" y="-9" width="3" height="19"><feGaussianBlur stdDeviation="3"/></filter>'''
halo='<circle cx="640" cy="392" r="400" fill="url(#a1)"/>'
ring='''<circle cx="640" cy="392" r="226" fill="none" stroke="#ffcf8a" stroke-width="42" filter="url(#ab)" opacity=".75"/><circle cx="640" cy="392" r="222" fill="none" stroke="url(#a2)" stroke-width="16"/><circle cx="640" cy="394" r="216" fill="#04060d"/><ellipse cx="640" cy="172" rx="150" ry="70" fill="#ffe9c4" filter="url(#ab)" opacity=".9"/><circle cx="640" cy="172" r="34" fill="#fff" filter="url(#ac)"/><circle cx="640" cy="172" r="21" fill="#fff"/><ellipse cx="640" cy="172" rx="250" ry="3.5" fill="#fff" filter="url(#ad)" opacity=".85"/>'''
def page(n,vb,body,extra=''):
    open(n+'.html','w',encoding='utf-8').write(f'<!doctype html><meta charset=utf-8><style>@font-face{{font-family:T;src:url(GeistTitre-Bold.ttf)}}*{{margin:0}}html,body{{background:transparent;overflow:hidden}}svg{{display:block;width:100vw;height:100vh}}</style><svg xmlns="http://www.w3.org/2000/svg" viewBox="{vb}" preserveAspectRatio="xMidYMid slice"><defs>{defs}</defs>{body}</svg>')
page('i-back','0 0 1280 768','<rect width="1280" height="768" fill="url(#a0)"/>'+halo)
page('i-front','0 0 1280 768',ring)
page('i-emblem','290 42 700 700',ring)
for n,w in (('i-shelf',1920),('i-shelfw',2320)):
    c=w/2
    page(n,f'0 0 {w} 720',f'<rect width="{w}" height="720" fill="url(#a0)"/><g transform="translate({c-1000} -20) scale(1)">{halo}{ring}</g><text x="{c+10}" y="418" font-family="T" font-size="170" fill="#fff">Minuit</text>')
