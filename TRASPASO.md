# TalduAO: traspaso a una conversación nueva (16/12)

## Qué es
RPG de acción isométrico (estilo Diablo 2/3 y Warcraft 3) en Godot 4.4.1 (GDScript, gl_compatibility). Servidor Python y bases de datos más adelante. El usuario habla español: responder en español. Modo "caveman" (respuestas cortas, primero la respuesta); lo persistido (código, docs, roadmap) y las preguntas van en prosa completa.

## Cómo trabajamos
- Etapas chicas. "Anota" / "actualiza roadmap" / "no apliques" = solo escribir en el roadmap, sin tocar código. "aplica" = implementar.
- Después de cada versión: zip del proyecto completo (`TalduAO_vX.Y.zip`, carpeta `talduao`), qué cambió, qué probar, y roadmap y memoria al día.
- Avisar cuando cambia `balance.xlsx`: el usuario debe copiar sus ediciones antes de reemplazar la carpeta. No guardar su Excel con openpyxl si tiene listas desplegables (se pierden).
- Pruebas: `godot --headless --fixed-fps 60 --script res://tests/smoke_test.gd` (95 comprobaciones, todas pasan). Godot 4.4.1 en `/tmp/Godot_v4.4.1-stable_linux.x86_64` (re-descargar de GitHub si falta; correr `--headless --import` antes de la primera prueba).

## Estado: v1.4 entregada (`TalduAO_v1.4.zip`)
Hecho: mapa 80x80 de campamentos con Excel de balance (`balance.xlsx` → `tools/excel_a_datos.py` → `data/balance/*.json`, y `tools/generar_mapa.py`); XP y niveles; IA hostil (patrulla, persecución, aviso, búsqueda, destrabado en grupos); defensa por resta (daño crítico = daño × (1 + %/100), luego se resta la defensa, mínimo 0); % de daño crítico; magias con un archivo por habilidad (`data/habilidades/*.json`, hojas Habilidades y EfectosHabilidad); ataque básico sale de Personajes; santuarios (hoja PuntosGuardado, revive en el último activado); mapa oscuro con radio de luz y exploración guardada local; tecla M con mapa en rombo; colores de daño (blanco base; amarillo con "!" crítico o con multiplicador; rojo al jugador, "!!" si es crítico).

## Pendiente inmediato (el usuario ya pidió "aplica")
1. **Integrar el personaje nuevo como guerrero.** Archivos: `Personaje_v2.glb` y `Personaje_v2.blend` (en las adjuntas de la conversación anterior). Ya inspeccioné el .glb: 1,9 MB, modelo con piel y esqueleto de 70 huesos, mide 1,0 de alto, trae Escudo (hueso `escudo.L`) y Espada (hueso `arma.R`), y **11 animaciones**: Atacar (1,27 s), Caminar (1,02), Correr (0,68), Defender (1,02), Esquivar (1,35), Magia (1,32), Morir (2,02), Quieto (4,02), Quieto_variante (3,52), Rezar (4,43), Sentarse (3,52). Las animaciones vienen sin repetición: hay que poner `LOOP_LINEAR` a Quieto, Caminar, Correr y Quieto_variante.
   Plan de conexión: Quieto/Caminar según el movimiento (velocidad de la animación atada a la velocidad), Atacar para ataque básico y Golpe poderoso, Magia para las magias, Morir al morir (hoy el modelo gira 90° con un tween), Rezar al activar un santuario, Quieto_variante cada tanto parado. Defender, Esquivar y Sentarse quedan sin uso por ahora.
   Código a tocar: `scripts/actors/actor.gd` (`_build_model`, `flash`, `swing`, `_on_died`, `revive`; hoy construye una cápsula con una barra blanca de arma y usa `_body_material` para el destello al recibir daño: con el modelo nuevo hay que destellar todas las mallas), `scripts/actors/player.gd`, `scripts/core/main.gd` (`player.setup(...)`). Los monstruos siguen con cápsulas. El modelo debe mirar hacia +Z (el código usa `atan2(dir.x, dir.z)`): verificar al renderizar.
2. **Velocidad del guerrero 3,15 en vez de 4,0** (3 base + 0,15 de clase). El usuario ya dijo "aplica" pero la respuesta se cortó: no está hecha. Se cambia en la hoja Personajes (`velocidad`).

## Pendientes anotados
- Aggro en dos fases (falta definir si el monstruo vuelve a dormirse).
- Mago y arquero (filas en Personajes, crecimiento por clase), clic sobre NPC, barra de habilidades 1 a 4.
- Nivel y XP todavía no se guardan (solo santuario y exploración, en `user://`).
- Servidor Python (FastAPI + WebSocket, SQLite → PostgreSQL), cuentas, ítems e inventario (la defensa viene de armaduras; **no** sube con el nivel), varios mapas, NPC y vendedores, multijugador.
- Posibles mejoras: que los hostiles rodeen al jugador en vez de hacer fila; la luz del mapa oscuro no la tapan muros.
- Duda abierta: el daño de efectos secundarios de magias (área) hoy sale blanco.

## Notas técnicas útiles
- Cámara ortográfica con rotación (-35.264°, 45°, 0): pantalla arriba = dirección (-1,0,-1); WASD = arriba/izquierda/abajo/derecha en pantalla.
- Mapa: 80x80, Inicio (8,71), Pueblo (40,40), 24 campamentos, 3 jefes, 3 cofres, 3 santuarios (8,67), (36,37), (56,40).
- `Main` ahora tiene `class_name Main` (`damage_look()` estático). La capa de oscuridad es un shader a pantalla completa que usa la profundidad de la escena.
- Los avisos inofensivos de Godot en modo headless ("Parameter t is null", recursos en uso al salir) se ignoran.
