"""Convierte balance.xlsx en los archivos que lee el juego (data/balance/*.json).
Uso (desde la carpeta del proyecto):  python3 tools/excel_a_datos.py
Necesita:  pip install openpyxl"""
import json, os, sys, warnings
from openpyxl import load_workbook

# Aviso inofensivo: el script solo lee el Excel y nunca lo guarda, así que no se pierden las listas desplegables.
warnings.filterwarnings("ignore", message="Data Validation extension is not supported")
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHEETS = {"Monstruos": "monstruos", "Campamentos": "campamentos", "Zonas": "zonas", "Cofres": "cofres",
          "Personajes": "personajes", "Pociones": "pociones", "PuntosGuardado": "puntos_guardado"}
THEMES = {"santuario"}
RESERVED_KEYS = set("WASDCMPR1234") | {"SPACE"}
errors = []


def clean(value):
    if isinstance(value, float) and value.is_integer():
        return int(value)
    if isinstance(value, str):
        return value.strip()
    return value


def table(ws):
    rows = list(ws.iter_rows(values_only=True))
    headers = [str(h).strip() for h in rows[0] if h is not None]
    out = []
    for row in rows[1:]:
        if all(c is None or str(c).strip() == "" for c in row):
            continue
        out.append({h: clean(v) for h, v in zip(headers, row)})
    return out


def rules(ws):
    out = {}
    for key, value, *_ in list(ws.iter_rows(values_only=True))[1:]:
        if key is None:
            continue
        if isinstance(value, str) and ";" in value:
            value = [float(x) for x in value.split(";")]
        out[str(key).strip()] = clean(value)
    return out


wb = load_workbook(os.path.join(ROOT, "balance.xlsx"), data_only=True)
missing = [s for s in list(SHEETS) + ["Reglas", "Habilidades", "EfectosHabilidad"] if s not in wb.sheetnames]
if missing:
    print("ERROR: a balance.xlsx le faltan las hojas: " + ", ".join(missing) + ". Usá el balance.xlsx nuevo.")
    sys.exit(1)
data = {name: table(wb[sheet]) for sheet, name in SHEETS.items()}
data["reglas"] = rules(wb["Reglas"])
if "Visual" in wb.sheetnames:  # luz, ambiente y brillo de personajes; opcional
    data["visual"] = rules(wb["Visual"])
abilities = table(wb["Habilidades"])
effects = table(wb["EfectosHabilidad"])

ids = {m["id"] for m in data["monstruos"]}
for c in data["campamentos"]:
    if c["monstruo"] not in ids:
        errors.append(f"Campamentos: monstruo desconocido '{c['monstruo']}' (fila {c['id']})")
    if c["tipo"] not in ("campamento", "jefe"):
        errors.append(f"Campamentos: tipo debe ser campamento o jefe (fila {c['id']})")
    if int(c["nivel_min"]) > int(c["nivel_max"]):
        errors.append(f"Campamentos: nivel_min mayor que nivel_max (fila {c['id']})")
    if c.get("respawn") in ("", None):
        c["respawn"] = None
if sum(1 for z in data["zonas"] if z.get("inicio") == "si") != 1:
    errors.append("Zonas: tiene que haber exactamente una zona con inicio = si")
for m in data["monstruos"]:
    if not str(m["color"]).startswith("#"):
        errors.append(f"Monstruos: el color de {m['id']} debe empezar con # (ej. #6fbf3a)")
    if int(m["tier"]) not in range(1, 6):
        errors.append(f"Monstruos: tier de {m['id']} debe ser de 1 a 5")
potion_ids = {p["id"] for p in data["pociones"]}
keys = []
for p in data["pociones"]:
    key = str(p["tecla"]).upper()
    keys.append(key)
    if len(key) != 1 or key in RESERVED_KEYS:
        errors.append(f"Pociones: la tecla de {p['id']} debe ser una letra libre (no W A S D C R ni 1 a 4)")
    if p["recurso"] not in ("vida", "mana"):
        errors.append(f"Pociones: recurso de {p['id']} debe ser vida o mana")
if len(set(keys)) != len(keys):
    errors.append("Pociones: dos pociones usan la misma tecla")
for chest in data["cofres"]:
    for part in str(chest.get("contenido") or "").split(";"):
        if part and (part.split(":")[0] not in potion_ids or not part.split(":")[1:]):
            errors.append(f"Cofres: contenido inválido en '{chest['id']}': '{part}' (formato id:cantidad)")
if not any(p["id"] == "guerrero" for p in data["personajes"]):
    errors.append("Personajes: falta la fila con id guerrero")
needed_columns = {"Personajes": ["critico_dano", "critico_dano_por_nivel"], "Monstruos": ["critico_dano"]}
for sheet, columns in needed_columns.items():
    rows = data["personajes" if sheet == "Personajes" else "monstruos"]
    for column in columns:
        if rows and column not in rows[0]:
            errors.append(f"{sheet}: falta la columna {column}. Usá el balance.xlsx nuevo.")
for kind, rows in (("Personajes", data["personajes"]), ("Monstruos", data["monstruos"])):
    for row in rows:
        if row.get("critico_dano") is not None and not 0 <= float(row["critico_dano"]) <= 2500:
            errors.append(f"{kind}: critico_dano de {row['id']} debe estar entre 0 y 2500 (% de daño extra)")


def probability(value, where):
    try:
        ok = 0 <= float(value) <= 1
    except (TypeError, ValueError):
        ok = False
    if not ok:
        errors.append(f"{where} debe ser un número de 0 a 1 (0.35 = 35 %)")


ability_ids = [a["id"] for a in abilities]
if len(set(ability_ids)) != len(ability_ids):
    errors.append("Habilidades: hay dos filas con el mismo id")
if "golpe_poderoso" not in ability_ids:
    errors.append("Habilidades: falta la fila golpe_poderoso")
if "ataque_basico" in ability_ids:
    print("AVISO: Habilidades: la fila ataque_basico ya no se usa (el ataque básico sale de la hoja Personajes). Podés borrarla.")
    abilities = [a for a in abilities if a["id"] != "ataque_basico"]
    effects = [e for e in effects if e["habilidad"] != "ataque_basico"]
    ability_ids.remove("ataque_basico")
ability_keys = []
for a in abilities:
    a["tecla"] = str(a.get("tecla") or "").upper()
    a["tipo"] = str(a.get("tipo") or "")
    if a["tipo"] not in ("fisica", "magia"):
        errors.append(f"Habilidades: tipo de {a['id']} debe ser fisica o magia")
    if a["tecla"]:
        ability_keys.append(a["tecla"])
        reserved = RESERVED_KEYS - set("1234")
        if len(a["tecla"]) != 1 or a["tecla"] in reserved or a["tecla"] in {str(p["tecla"]).upper() for p in data["pociones"]}:
            errors.append(f"Habilidades: la tecla de {a['id']} debe ser 1 a 4 o una letra libre (no W A S D C R ni las de las pociones)")
    for column in ("enfriamiento", "mana"):
        if not isinstance(a.get(column), (int, float)):
            errors.append(f"Habilidades: {column} de {a['id']} debe ser un número")
    if a["tipo"] == "fisica":
        if not isinstance(a.get("multiplicador"), (int, float)):
            errors.append(f"Habilidades: {a['id']} es fisica y necesita multiplicador")
        a["puede_fallar"] = str(a.get("puede_fallar") or "no")
    elif a["tipo"] == "magia":
        for column in ("dano", "alcance"):
            if not isinstance(a.get(column), (int, float)):
                errors.append(f"Habilidades: {a['id']} es magia y necesita {column}")
        a["critico"] = a.get("critico") or 0
        probability(a["critico"], f"Habilidades: critico de {a['id']}")
        if a.get("critico_dano") is None:
            a["critico_dano"] = 50
        if not isinstance(a["critico_dano"], (int, float)) or not 0 <= a["critico_dano"] <= 2500:
            errors.append(f"Habilidades: critico_dano de {a['id']} debe estar entre 0 y 2500 (% de daño extra)")
    a["efectos"] = []
if len(set(ability_keys)) != len(ability_keys):
    errors.append("Habilidades: dos habilidades usan la misma tecla")
by_id = {a["id"]: a for a in abilities}
for e in effects:
    spell = by_id.get(e["habilidad"])
    if spell is None or spell["tipo"] != "magia":
        errors.append(f"EfectosHabilidad: '{e['habilidad']}' no es una magia de la hoja Habilidades")
        continue
    if e["tipo"] != "area_dano":
        errors.append(f"EfectosHabilidad: tipo '{e['tipo']}' desconocido (por ahora solo area_dano)")
    probability(e["probabilidad"], f"EfectosHabilidad: probabilidad de {e['habilidad']}")
    for column in ("valor", "radio", "duracion"):
        if not isinstance(e.get(column), (int, float)) or e[column] < 0:
            errors.append(f"EfectosHabilidad: {column} de {e['habilidad']} debe ser un número de 0 o más")
    spell["efectos"].append({k: e[k] for k in ("tipo", "probabilidad", "valor", "radio", "duracion")})
chest_cells = {(c["x"], c["z"]) for c in data["cofres"]}
point_ids = set()
for sp in data["puntos_guardado"]:
    if sp["id"] in point_ids:
        errors.append(f"PuntosGuardado: id repetido '{sp['id']}'")
    point_ids.add(sp["id"])
    if sp["tema"] not in THEMES:
        errors.append(f"PuntosGuardado: tema '{sp['tema']}' de {sp['id']} no existe (temas: {', '.join(sorted(THEMES))})")
    if not (2 <= sp["x"] <= 77 and 2 <= sp["z"] <= 77):
        errors.append(f"PuntosGuardado: {sp['id']} fuera del mapa (x, z de 2 a 77)")
    if (sp["x"], sp["z"]) in chest_cells:
        errors.append(f"PuntosGuardado: {sp['id']} está en la misma casilla que un cofre")
    sp["mensaje"] = sp.get("mensaje") or ""
if errors:
    print("\n".join("ERROR: " + e for e in errors)); sys.exit(1)

out_dir = os.path.join(ROOT, "data", "balance")
os.makedirs(out_dir, exist_ok=True)
for name, content in data.items():
    with open(os.path.join(out_dir, name + ".json"), "w", encoding="utf-8") as f:
        json.dump(content, f, ensure_ascii=False, indent=1)
ability_dir = os.path.join(ROOT, "data", "habilidades")  # un archivo por habilidad
os.makedirs(ability_dir, exist_ok=True)
for old in os.listdir(ability_dir):
    if old.endswith(".json"):
        os.remove(os.path.join(ability_dir, old))
for a in abilities:
    with open(os.path.join(ability_dir, a["id"] + ".json"), "w", encoding="utf-8") as f:
        json.dump(a, f, ensure_ascii=False, indent=1)
print(f"OK: {len(abilities)} habilidades, {len(effects)} efectos, {len(data['puntos_guardado'])} puntos de guardado, "
      f"{len(data['monstruos'])} monstruos, {len(data['campamentos'])} filas de campamentos, "
      f"{len(data['zonas'])} zonas, {len(data['cofres'])} cofres, {len(data['personajes'])} personajes, {len(data['pociones'])} pociones.")
