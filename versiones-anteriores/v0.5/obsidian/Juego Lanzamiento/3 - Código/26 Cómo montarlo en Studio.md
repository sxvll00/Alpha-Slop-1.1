---
tags: [juego-lanzamiento, código]
estado: borrador v0.1
---
# 26 Cómo montarlo en Studio
↑ [[00 Índice Lanzamiento]] · Ver [[20 Arquitectura del código]]

## Pasos
1. Abre Roblox Studio con una **Baseplate** nueva.
2. En **ReplicatedStorage** crea:
   - un `ModuleScript` llamado **Config** y pega [[21 Config (código)]]
   - un `ModuleScript` llamado **Formulas** y pega [[22 Formulas (código)]]
3. En **ServerScriptService** crea:
   - un `ModuleScript` llamado **DataManager** y pega [[23 DataManager (código)]]
   - un `Script` llamado **GameServer** y pega [[24 GameServer (código)]]
4. En **StarterPlayer → StarterPlayerScripts** crea un `LocalScript` llamado **ClientUI** y pega [[25 ClientUI (código)]].
5. **Home → Game Settings → Security → Enable Studio Access to API Services**, para que funcione el DataStore. El juego tiene que estar publicado.
6. Pulsa **Play**.

⚠️ Los nombres tienen que ser **exactos** (mayúsculas incluidas), porque los scripts se buscan con `WaitForChild("Config")`, etc.

## Qué deberías ver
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
