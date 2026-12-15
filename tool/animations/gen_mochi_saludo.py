"""Genera la animación Lottie de Mochi saludando (vectorial, recreada desde assets/mochi.png).
Todas las coordenadas de dibujo están en el espacio de píxeles de la imagen (1932x1932);
un null raíz las escala al lienzo de 512x512.

Uso (desde la raíz del repo):
    python tool/animations/gen_mochi_saludo.py assets/animations/mochi_saludo.json
"""
import json, re, sys

FPS, OP, W, H = 60, 180, 512, 512


def hexc(h, a=1):
    h = h.lstrip('#')
    return [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)] + [a]


INK = hexc('#1B1B24')
WHITE = hexc('#FFFDF8')
NAVY = hexc('#2B2D5C')
PINK = hexc('#F7A6A6')
CHEEK = hexc('#F9A3A8')
ORANGE = hexc('#F59A35')
RED = hexc('#EE3B3B')
EMERALD = hexc('#10B981')
EMERALD_DK = hexc('#0E9F6E')
GOLD = hexc('#F6BA2E')
GOLD_HI = hexc('#FFD75E')
GOLD_DK = hexc('#E0901E')
COIN = hexc('#F8C24A')
COIN_EDGE = hexc('#E39B2C')
SW = 9  # grosor del contorno (px de imagen)

EASE_IO = {"i": {"x": [0.45], "y": [1]}, "o": {"x": [0.55], "y": [0]}}


# ---------- helpers ----------
def st(v):
    return {"a": 0, "k": v}


def anim(keys, dims=1):
    """keys: [(t, value)] ; ease in-out entre todos."""
    out = []
    for n, (t, v) in enumerate(keys):
        v = v if isinstance(v, list) else [v]
        k = {"t": t, "s": v}
        if n < len(keys) - 1:
            k["i"] = {"x": [0.45] * dims, "y": [1] * dims}
            k["o"] = {"x": [0.55] * dims, "y": [0] * dims}
        out.append(k)
    return {"a": 1, "k": out}


def path(d):
    """SVG absoluto (M, L, C, Z) -> path Lottie."""
    toks = re.findall(r'[MLCZ]|-?\d+\.?\d*', d)
    v, i, o = [], [], []
    closed = False
    cur = None
    k = 0
    while k < len(toks):
        t = toks[k]
        if t == 'M':
            cur = [float(toks[k + 1]), float(toks[k + 2])]
            v.append(cur); i.append([0, 0]); o.append([0, 0]); k += 3
        elif t == 'L':
            p = [float(toks[k + 1]), float(toks[k + 2])]
            v.append(p); i.append([0, 0]); o.append([0, 0]); cur = p; k += 3
        elif t == 'C':
            c1 = [float(x) for x in toks[k + 1:k + 3]]
            c2 = [float(x) for x in toks[k + 3:k + 5]]
            p = [float(x) for x in toks[k + 5:k + 7]]
            o[-1] = [c1[0] - cur[0], c1[1] - cur[1]]
            v.append(p); i.append([c2[0] - p[0], c2[1] - p[1]]); o.append([0, 0])
            cur = p; k += 7
        elif t == 'Z':
            closed = True; k += 1
        else:
            raise ValueError(t)
    if closed and len(v) > 1 and abs(v[0][0] - v[-1][0]) < .01 and abs(v[0][1] - v[-1][1]) < .01:
        i[0] = i[-1]; v.pop(); i.pop(); o.pop()
    return {"i": i, "o": o, "v": v, "c": closed}


def sh(d):
    return {"ty": "sh", "ks": st(path(d))}


def el(x, y, w, h):
    return {"ty": "el", "p": st([x, y]), "s": st([w, h])}


def rc(x, y, w, h, r):
    return {"ty": "rc", "p": st([x, y]), "s": st([w, h]), "r": st(r)}


def fl(c, o=100):
    return {"ty": "fl", "c": c if isinstance(c, dict) and "a" in c else st(c),
            "o": o if isinstance(o, dict) else st(o), "r": 1}


def stroke(c=INK, w=SW):
    return {"ty": "st", "c": st(c), "o": st(100), "w": st(w), "lc": 2, "lj": 2, "ml": 4}


def tr(p=(0, 0), a=(0, 0), s=None, r=None, o=None):
    return {"ty": "tr", "p": st(list(p)), "a": st(list(a)),
            "s": s if isinstance(s, dict) else st(list(s or (100, 100))),
            "r": r if isinstance(r, dict) else st(r or 0),
            "o": o if isinstance(o, dict) else st(o or 100),
            "sk": st(0), "sa": st(0)}


def gr(name, items, t=None):
    return {"ty": "gr", "nm": name, "it": items + [t or tr()]}


def lines(name, ds, c=INK, w=SW):
    return gr(name, [sh(d) for d in ds] + [stroke(c, w)])


def blob(name, d, fill, outline=True, w=SW):
    its = [sh(d)]
    if outline:
        its.append(stroke(INK, w))
    its.append(fl(fill))
    return gr(name, its)


layers = []
IND = [0]


def layer(name, shapes=None, parent=1, ks=None, mask=None, ty=4):
    IND[0] += 1
    L = {"ddd": 0, "ind": IND[0], "ty": ty, "nm": name, "sr": 1,
         "ks": ks or {"o": st(100), "r": st(0), "p": st([0, 0, 0]), "a": st([0, 0, 0]), "s": st([100, 100, 100])},
         "ao": 0, "ip": 0, "op": OP, "st": 0, "bm": 0}
    if parent:
        L["parent"] = parent
    if ty == 4:
        L["shapes"] = shapes or []
    if mask:
        L["hasMask"] = True
        L["masksProperties"] = [{"inv": False, "mode": "a", "pt": st(path(mask)), "o": st(100),
                                 "x": st(0), "nm": "mask"}]
    layers.append(L)
    return IND[0]


# ---------- geometría (px de imagen) ----------
HEAD = ("M 880,440 C 930,428 1010,428 1060,440 C 1110,400 1185,335 1215,332 "
        "C 1252,330 1276,450 1286,560 C 1322,640 1322,780 1272,842 "
        "C 1200,918 1080,942 965,942 C 850,942 730,918 663,846 "
        "C 612,780 614,640 648,565 C 658,450 680,335 715,332 C 745,335 820,395 880,440 Z")
BODY = ("M 700,860 C 682,950 670,1030 666,1100 C 612,1170 586,1260 588,1340 "
        "C 590,1440 640,1505 712,1528 L 1236,1528 C 1320,1505 1370,1432 1372,1340 "
        "C 1374,1240 1332,1150 1294,1080 C 1290,1000 1276,930 1244,860 Z")
ARM = ("M 478,684 C 468,612 518,584 566,584 C 622,584 657,622 656,684 "
       "L 708,905 L 770,1125 L 684,1134 C 612,1082 546,984 516,866 C 505,812 488,752 478,684 Z")
PIVOT = (712, 1085)  # hombro
SHADOW_OFF = (16, 13)

# Root null: pasa del espacio imagen al lienzo 512
ROOT = layer("root", ty=3, parent=None, ks={
    "o": st(100), "r": st(0), "p": st([256, 262, 0]), "a": st([965, 960, 0]), "s": st([36, 36, 100])})

# Pivote del brazo que saluda: balanceo suave, 3 vaivenes por ciclo (bucle perfecto)
WAVE = [(0, 4), (30, -9), (60, 4), (90, -9), (120, 4), (150, -9), (180, 4)]
ARMP = layer("brazo_pivote", ty=3, ks={
    "o": st(100), "r": anim(WAVE), "p": st([*PIVOT, 0]), "a": st([*PIVOT, 0]), "s": st([100, 100, 100])})

# Campana: oscilación suave alrededor de la argolla
BELL_PIV = (965, 966)
BELLP = layer("cascabel_pivote", ty=3, ks={
    "o": st(100), "r": anim([(0, 5), (45, -5), (90, 5), (135, -5), (180, 5)]),
    "p": st([*BELL_PIV, 0]), "a": st([*BELL_PIV, 0]), "s": st([100, 100, 100])})

# Orden: el primero en la lista es el que queda arriba. Construimos en una lista y luego la ordenamos.
stack = []  # (name, kwargs) de arriba hacia abajo


def add(name, shapes, parent=ROOT, mask=None, ks=None):
    stack.append(dict(name=name, shapes=shapes, parent=parent, mask=mask, ks=ks))


# 1) Cascabel + brillo
shine_o = anim([(0, 30), (40, 95), (70, 30), (130, 95), (160, 30), (180, 30)])
spark_s = anim([(0, [0, 0]), (34, [0, 0]), (48, [100, 100]), (64, [0, 0]),
                (124, [0, 0]), (138, [100, 100]), (154, [0, 0]), (180, [0, 0])], dims=2)
spark_r = anim([(0, 0), (64, 45), (124, 45), (154, 90), (180, 90)])
gold_c = anim([(0, GOLD), (40, GOLD_HI), (70, GOLD), (130, GOLD_HI), (160, GOLD), (180, GOLD)], dims=4)
STAR = "M 0,-26 C 3,-6 6,-3 26,0 C 6,3 3,6 0,26 C -3,6 -6,3 -26,0 C -6,-3 -3,-6 0,-26 Z"
add("cascabel", [
    gr("destello", [sh(STAR), fl(hexc('#FFFBE6'))],
       tr(p=(1022, 990), s=spark_s, r=spark_r)),
    gr("brillo", [el(942, 1002, 30, 18), fl(hexc('#FFFFFF'), shine_o)],
       tr(p=(942, 1002), a=(942, 1002), r=-30)),
    lines("ranura", ["M 965,1052 L 965,1074"], INK, 8),
    gr("ranura_punto", [el(965, 1050, 16, 16), fl(INK)]),
    lines("banda", ["M 914,1008 C 940,1024 990,1024 1016,1008", "M 916,1022 C 942,1037 988,1037 1014,1022"], GOLD_DK, 7),
    gr("cuerpo", [el(965, 1024, 108, 104), stroke(INK, 8), fl(gold_c)]),
    gr("argolla", [el(965, 968, 28, 24), stroke(INK, 7), fl(GOLD)]),
], parent=BELLP)

# 4) Collar + babero esmeralda
add("collar_babero", [
    lines("babero_pliegue", ["M 800,1010 C 830,1060 880,1095 930,1110"], EMERALD_DK, 7),
    blob("babero", "M 760,944 C 850,976 1080,976 1170,944 C 1178,1062 1082,1138 965,1138 "
                   "C 848,1138 752,1062 760,944 Z", EMERALD),
    blob("collar", "M 722,888 C 800,948 1130,948 1212,888 L 1214,920 C 1132,984 800,984 720,920 Z", RED),
])

# 2) Pata que sostiene la moneda
add("pata_moneda", [
    lines("dedos", ["M 1122,1236 C 1120,1222 1121,1212 1125,1204", "M 1154,1238 C 1153,1224 1154,1214 1158,1206"], INK, 7),
    gr("pata", [sh("M 1078,1096 C 1056,1140 1056,1200 1088,1232 C 1118,1258 1172,1252 1194,1218 "
                  "C 1214,1182 1204,1130 1182,1092 Z"), fl(WHITE)]),
    lines("pata_linea", ["M 1078,1096 C 1056,1140 1056,1200 1088,1232 C 1118,1258 1172,1252 1194,1218 "
                         "C 1214,1182 1204,1130 1182,1092"]),
])

# 3) Moneda koban (千万両)
KANJI = [
    "M -34,-168 L 30,-182", "M -50,-128 L 50,-128", "M 0,-176 L 0,-78",          # 千
    "M -50,-36 L 50,-36", "M -8,-36 C -12,4 -28,34 -48,50", "M -8,-4 L 36,-4 C 38,28 32,46 12,52",  # 万
    "M -50,78 L 50,78", "M -38,100 L -38,176", "M -38,100 L 38,100 L 38,176",
    "M 0,78 L 0,152", "M -20,124 L -20,152 L 20,152 L 20,124",                    # 両
]
add("moneda", [
    gr("moneda_grupo", [
        gr("kanji_g", [lines("kanji", KANJI, GOLD_DK, 15)], tr(p=(0, 22), s=(80, 80))),
        gr("borde_int", [rc(0, 0, 232, 384, 110), stroke(GOLD_DK, 7)]),
        gr("cara", [rc(0, 0, 286, 440, 140), stroke(INK, SW), fl(COIN)]),
        gr("canto", [rc(18, 8, 286, 440, 140), stroke(INK, SW), fl(COIN_EDGE)]),
    ], tr(p=(1012, 1352), r=22)),
])

# 5) Cara (encima de la cabeza)
EYES = []
for ex in (843, 1088):
    EYES.append(gr(f"ojo_{ex}", [el(ex, 660, 44, 48), fl(INK)],
                   tr(p=(ex, 660), a=(ex, 660),
                      s=anim([(0, [100, 100]), (96, [100, 100]), (102, [100, 8]), (110, [100, 100]), (180, [100, 100])], dims=2))))
add("cara", [
    *EYES,
    lines("cejas", ["M 826,572 C 832,580 836,592 836,604", "M 846,566 C 852,576 856,588 855,598",
                    "M 1104,572 C 1098,580 1094,592 1094,604", "M 1084,566 C 1078,576 1074,588 1075,598"], INK, 5),
    lines("boca", ["M 886,764 C 906,792 952,792 965,752 C 978,792 1024,792 1044,764"], INK, 8),
    blob("nariz", "M 940,704 C 950,698 980,698 990,704 C 984,716 972,726 965,728 C 958,726 946,716 940,704 Z", PINK, w=6),
    lines("bigotes", ["M 724,716 L 640,708", "M 726,744 L 592,750", "M 726,770 L 612,804",
                      "M 1206,716 L 1290,708", "M 1206,744 L 1300,748", "M 1206,770 L 1292,800",
                      "M 1325,705 L 1368,710", "M 1327,738 L 1372,745", "M 1322,770 L 1360,782"], INK, 5),
    gr("mejillas", [el(765, 742, 128, 122), el(1165, 742, 128, 122), fl(CHEEK)]),
    lines("rayas", ["M 912,444 L 918,500", "M 962,440 L 962,508", "M 1012,444 L 1006,500"], ORANGE, 17),
    gr("oreja_int_izq", [sh("M 700,536 C 702,470 712,400 726,372 C 762,388 800,420 820,452 "
                            "C 780,470 735,505 700,536 Z"), fl(PINK)]),
    gr("oreja_int_der", [sh("M 1116,458 C 1140,420 1176,388 1206,372 C 1220,410 1228,480 1226,540 "
                            "C 1196,505 1160,478 1116,458 Z"), fl(PINK)]),
    lines("pelito_orejas", ["M 756,470 L 780,456 L 770,480 L 792,470", "M 1150,466 L 1172,458 L 1162,482 L 1186,476"], INK, 5),
])
add("cabeza_linea", [gr("linea", [sh(HEAD), stroke()])])
add("cabeza_mancha", [gr("mancha", [sh("M 715,332 C 745,335 820,395 880,440 C 892,510 862,590 780,614 "
                                       "C 720,632 668,628 640,612 L 640,320 Z"), fl(NAVY)])], mask=HEAD)
add("cabeza", [gr("relleno", [sh(HEAD), fl(WHITE)])])

# 6) Cuerpo
add("cuerpo_detalles", [
    lines("patas_traseras", ["M 700,1440 C 740,1428 790,1432 806,1446", "M 1150,1440 C 1196,1428 1240,1434 1258,1448",
                             "M 726,1186 C 770,1214 802,1282 816,1336",
                             "M 1132,1078 C 1110,1090 1094,1098 1080,1104"]),
    lines("dedos_traseros", ["M 744,1496 L 744,1528", "M 780,1500 L 780,1528",
                             "M 1170,1500 L 1170,1528", "M 1206,1496 L 1206,1528"], INK, 7),
    gr("pies", [sh("M 712,1528 C 700,1470 740,1452 790,1456 C 832,1460 852,1490 846,1528"),
                sh("M 1124,1528 C 1120,1490 1140,1460 1182,1456 C 1230,1452 1260,1480 1250,1528"),
                stroke(INK, SW), fl(WHITE)]),
    gr("linea", [sh(BODY), stroke()]),
])
add("cuerpo_manchas", [
    gr("manchas", [el(612, 1318, 170, 200), el(1300, 1078, 130, 170), fl(NAVY)]),
    lines("rayas", ["M 1268,1240 L 1350,1212", "M 1270,1300 L 1356,1290", "M 1290,1354 L 1352,1366"], ORANGE, 22),
], mask=BODY)
add("cuerpo", [gr("relleno", [sh(BODY), fl(WHITE)])])

# 7) Brazo que saluda (hijo del pivote)
add("brazo_linea", [
    lines("dedos", ["M 504,716 C 520,728 540,726 550,712", "M 550,712 C 562,726 584,724 594,708",
                    "M 594,708 C 610,700 616,682 608,664", "M 530,712 C 528,690 534,672 548,662"], INK, 7),
    gr("linea", [sh(ARM), stroke()]),
], parent=ARMP)
add("brazo_mancha", [gr("mancha", [el(556, 930, 150, 170), fl(NAVY)])], parent=ARMP, mask=ARM)
add("brazo", [gr("relleno", [sh(ARM), fl(WHITE)])], parent=ARMP)

# 8) Sombras (al fondo, sin cortes: cada silueta proyecta su propia sombra)
OFF = {"o": st(100), "r": st(0), "p": st([*SHADOW_OFF, 0]), "a": st([0, 0, 0]), "s": st([100, 100, 100])}
add("sombra_brazo", [gr("s", [sh(ARM), stroke(INK, SW), fl(INK)])], parent=ARMP, ks=OFF)
add("sombra_cuerpo", [gr("s", [sh(HEAD), sh(BODY), stroke(INK, SW), fl(INK)])], ks=OFF)
add("sombra_suelo", [gr("s", [el(965, 1548, 840, 118), fl(INK)])])

for s in stack:
    layer(s["name"], s["shapes"], parent=s["parent"], ks=s["ks"], mask=s["mask"])

# nulls (ROOT, ARMP, BELLP) fueron añadidos primero; el orden de dibujo sólo afecta a capas visibles
doc = {"v": "5.7.4", "fr": FPS, "ip": 0, "op": OP, "w": W, "h": H, "nm": "Mochi saludo",
       "ddd": 0, "assets": [], "layers": layers, "markers": []}
out = sys.argv[1]
with open(out, "w", encoding="utf-8") as f:
    json.dump(doc, f, separators=(",", ":"))
print("ok", out, len(json.dumps(doc)))
