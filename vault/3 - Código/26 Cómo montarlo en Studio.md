---
tags: [juego-lanzamiento, código]
estado: borrador v0.1
---
# 26 Cómo montarlo en Studio
↑ [[00 Índice]] · Ver [[20 Arquitectura del código]]

## Opción rápida: abrir el archivo de lugar
En la bóveda hay `Studio/JuegoLanzamiento.rbxlx`, con el Baseplate, el SpawnLocation y todos los scripts ya colocados.
1. Ábrelo con doble clic, o desde Studio con **File → Open from File**.
2. Pulsa **Play**.
3. Para guardar datos de verdad: **File → Publish to Roblox** y después **Game Settings → Security → Enable Studio Access to API Services**. Hasta entonces se juega con datos temporales (sale un aviso amarillo en el Output, y es normal).

## Opción manual (pegando los scripts)
1. Abre Roblox Studio con una **Baseplate** nueva.
2. En **ReplicatedStorage** crea:
   - un `ModuleScript` llamado **Config** y pega [[21 Config (código)]]
   - un `ModuleScript` llamado **Formulas** y pega [[22 Formulas (código)]]
3. En **ServerScriptService** crea:
   - un `ModuleScript` llamado **DataManager** y pega [[23 DataManager (código)]]
   - un `ModuleScript` llamado **MapBuilder** y pega [[28 MapBuilder (código)]]
   - un `ModuleScript` llamado **PetFarms** y pega [[29 PetFarms (código)]]
   - un `Script` llamado **GameServer** y pega [[24 GameServer (código)]]
4. En **StarterPlayer → StarterPlayerScripts** crea un `LocalScript` llamado **ClientUI** y pega [[25 ClientUI (código)]].
5. **Home → Game Settings → Security → Enable Studio Access to API Services**, para que funcione el DataStore. El juego tiene que estar publicado.
6. Pulsa **Play**.

⚠️ Los nombres tienen que ser **exactos** (mayúsculas incluidas), porque los scripts se buscan con `WaitForChild("Config")`, etc.

## Qué deberías ver
- El mapa por zonas ([[50 La granja (mapa)]]): apareces en la plaza del lobby, con el Mercado a la izquierda (tienda, rebirth, gamepasses, biomas y el ranking "🏆 TOP ALTURA", [[43 Leaderboard global]]), la Zona de Entrenamiento a la derecha (gimnasio, cascada y pista, [[40 Zonas de entrenamiento]]) y las 4 granjas de mascotas abajo ([[47 Granjas de mascotas]]).
- Botones de Modo Fusionar, Mejorar objeto, Auto-Entrenar y Auto-Lanzar a la izquierda. En Studio son gratis mientras los IDs de gamepass estén a 0 ([[44 Auto-entrenar y auto-lanzar]]).
- Las stats arriba a la izquierda, el botón Rebirth y el botón Mascotas debajo.
- Los biomas a la derecha. Los bloqueados con 🔒.
- Abajo, los 3 botones de entrenar y LANZAR.
- La tabla de jugadores con Fuerza, Récord y Rebirths.

## Problemas típicos
| Síntoma | Causa probable |
|---|---|
| "Cargando..." no cambia | GameServer no está en ServerScriptService o no es un `Script` |
| Te echa al entrar ("No se pudieron cargar tus datos") | API Services está desactivado o el juego no está publicado |
| `Infinite yield on Remotes` | GameServer tiene un error. Mira la consola (Output) |
| `Config is not a valid member` | Nombre mal escrito o no es un ModuleScript |

Si sale otro error, copia el mensaje del Output y pásamelo.
