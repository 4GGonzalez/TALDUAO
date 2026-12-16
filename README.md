# TalduAO v1.4

## Abrir
1. Instalar Godot 4.4 o superior (versión estándar).
2. En el administrador de proyectos: Importar, elegir `project.godot`.
3. Presionar F5.

## Controles
- W, A, S, D: mover
- Clic izquierdo sobre un enemigo en rango: atacar (mantener para repetir)
- Barra espaciadora: ataque hacia el mouse (mantener para repetir)
- Clic derecho sobre un enemigo: Golpe poderoso
- 1: Golpe poderoso, 2: Bola de fuego (magia). Las teclas se editan en la hoja Habilidades
- Clic sobre un santuario cercano: guardar; al morir (R) revivís en el último activado
- Q: poción de vida, E: poción de maná (teclas editables en el Excel)
- C: personaje (nivel y estadísticas)
- M: mapa explorado
- Rueda: zoom
- R: revivir (conserva nivel; todavía no se guarda al cerrar)

## Dónde editar
- Mapa: `data/maps/map_01.json`
- Habilidades: hoja Habilidades y EfectosHabilidad del Excel; el script crea un archivo por habilidad en `data/habilidades/`

## Balance desde Excel
1. Editá `balance.xlsx` (hoja LEEME explica cada columna) y guardalo.
2. Ejecutá `tools/actualizar_datos.bat` (necesita Python y `pip install openpyxl`).
3. Abrí el juego.

## Daño y defensa
En ataques físicos: daño del golpe, después crítico (daño × (1 + % / 100)), después se resta la defensa (mínimo 0).
Las magias tienen daño fijo, no restan la defensa, y pueden tener crítico propio y efectos secundarios.

## Santuarios
Clic sobre un santuario cercano para activarlo. Posiciones en la hoja PuntosGuardado. El último activado se guarda en este equipo (`user://progreso_guerrero.json`) hasta que exista el servidor.

## Mapa oscuro
El mapa empieza oscuro y se descubre alrededor del personaje (`radio_luz` en la hoja Reglas). Fuera de la luz, lo explorado se ve atenuado y sin hostiles. Se guarda en este equipo (`user://exploracion_guerrero.json`) hasta que exista el servidor. `mapa_oscuro = no` en Reglas lo desactiva.

## Cofres
Clic sobre un cofre cerca del personaje para abrirlo.
