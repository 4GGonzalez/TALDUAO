"""Genera el terreno de data/maps/map_01.json a partir de data/balance (campamentos, zonas, cofres).
Uso (desde la carpeta del proyecto):  python3 tools/generar_mapa.py
Los claros de tierra y los caminos salen de las posiciones de campamentos, jefes y zonas.
Las posiciones de los monstruos NO se escriben acá: las calcula el juego."""
import json, math, random, collections

N = 80
rng = random.Random(5)
load = lambda name: json.load(open(f"data/balance/{name}.json", encoding="utf-8"))
zonas, camp_rows, cofres, santuarios = load("zonas"), load("campamentos"), load("cofres"), load("puntos_guardado")

inicio = next((z["x"], z["z"]) for z in zonas if z["inicio"] == "si")
camps, bosses = [], []
for r in camp_rows:
    point = (int(r["x"]), int(r["z"]))
    bucket = bosses if r["tipo"] == "jefe" else camps
    if point not in bucket:
        bucket.append(point)
town_points = [(z["x"], z["z"]) for z in zonas if z["inicio"] != "si"]
for p in camps + bosses + town_points + [inicio]:
    assert 2 <= p[0] <= N - 3 and 2 <= p[1] <= N - 3, f"posición fuera del mapa: {p}"

g = [['.'] * N for _ in range(N)]
protected = set()


def disc(c, r):
    return [(x, z) for x in range(c[0] - r, c[0] + r + 1) for z in range(c[1] - r, c[1] + r + 1)
            if math.dist((x, z), c) <= r and 0 < x < N - 1 and 0 < z < N - 1]


# caminos de tierra: árbol mínimo entre todos los puntos, con curvas
points = [inicio] + town_points + bosses + camps
linked, rest, edges = [points[0]], points[1:], []
while rest:
    a, b = min(((p, q) for p in linked for q in rest), key=lambda e: math.dist(*e))
    edges.append((a, b)); linked.append(b); rest.remove(b)
road = set()
for a, b in edges:
    length = max(math.dist(a, b), 1)
    ux, uz = (b[0] - a[0]) / length, (b[1] - a[1]) / length
    phase, waves = rng.uniform(0, 6.28), max(1, round(length / 14))
    for i in range(int(length * 2) + 1):
        t = i / (length * 2)
        off = 2.5 * math.sin(t * math.pi * waves + phase) * math.sin(t * math.pi)
        x, z = a[0] + (b[0] - a[0]) * t - uz * off, a[1] + (b[1] - a[1]) * t + ux * off
        for dx in (0, 1):
            for dz in (0, 1):
                cell = (int(x) + dx, int(z) + dz)
                if 0 < cell[0] < N - 1 and 0 < cell[1] < N - 1:
                    road.add(cell)
for x, z in road:
    g[z][x] = ','
    protected.add((x, z))

# claros de campamentos y jefes
for c in camps + bosses:
    protected.update(disc(c, 5))
    for x, z in disc(c, 2):
        g[z][x] = ','
# zonas seguras y cofres: sin árboles
for zone in zonas:
    h = int(zone["mitad"])
    for x in range(zone["x"] - h - 1, zone["x"] + h + 2):
        for z in range(zone["z"] - h - 1, zone["z"] + h + 2):
            protected.add((x, z))
for chest in cofres:
    protected.update(disc((chest["x"], chest["z"]), 2))
for point in santuarios:
    protected.update(disc((point["x"], point["z"]), 2))
# esquina libre junto al muro oeste (la usa la prueba)
protected.update((x, z) for x in range(1, 4) for z in range(4, 7))

for z in range(N):
    for x in range(N):
        if x in (0, N - 1) or z in (0, N - 1):
            g[z][x] = '#'
        elif (x, z) not in protected:
            r = rng.random()
            g[z][x] = 'T' if r < 0.24 else ('R' if r < 0.27 else '.')

# todo lo libre debe ser alcanzable desde el inicio
seen = {inicio}; q = collections.deque(seen)
while q:
    x, z = q.popleft()
    for n in ((x+1,z),(x-1,z),(x,z+1),(x,z-1)):
        if n not in seen and g[n[1]][n[0]] not in '#TR':
            seen.add(n); q.append(n)
isolated = 0
for z in range(N):
    for x in range(N):
        if g[z][x] not in '#TR' and (x, z) not in seen:
            g[z][x] = 'T'; isolated += 1

rows = [''.join(r) for r in g]
out = ['{', '  "name": "Tierras de campamentos",', '  "legend": "# muro, T arbol, R roca, . pasto, , tierra",',
       '  "rows": [', ',\n'.join(f'    "{r}"' for r in rows), '  ]', '}']
open('data/maps/map_01.json', 'w', encoding='utf-8').write('\n'.join(out) + '\n')
print(f"Mapa {N}x{N}: {len(camps)} campamentos, {len(bosses)} jefes, {len(cofres)} cofres, {len(santuarios)} puntos de guardado, {isolated} casillas aisladas tapadas")
