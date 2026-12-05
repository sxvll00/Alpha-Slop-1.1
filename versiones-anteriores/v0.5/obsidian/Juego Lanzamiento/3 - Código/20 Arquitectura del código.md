---
tags: [juego-lanzamiento, código]
estado: borrador v0.1
---
# 20 Arquitectura del código
↑ [[00 Índice Lanzamiento]] · Montaje: [[26 Cómo montarlo en Studio]]

## Árbol en Studio
- **ReplicatedStorage**
  - `Config` (ModuleScript) → [[21 Config (código)]]
  - `Formulas` (ModuleScript) → [[22 Formulas (código)]]
  - `Remotes` (Folder, lo crea el servidor)
- **ServerScriptService**
  - `DataManager` (ModuleScript) → [[23 DataManager (código)]]
  - `GameServer` (Script) → [[24 GameServer (código)]]
- **StarterPlayer → StarterPlayerScripts**
  - `ClientUI` (LocalScript) → [[25 ClientUI (código)]]

## Quién hace qué
| Script | Lado | Responsabilidad |
|---|---|---|
| Config | Compartido | Todos los números de balance (stats, biomas, mascotas, rarezas, suerte) |
| Formulas | Compartido | Funciones puras: altura, rotura, suerte, tirar mascota, abreviar números |
| DataManager | Servidor | Cargar y guardar en DataStore, autosave, BindToClose |
| GameServer | Servidor | Crea los Remotes, valida cada acción, calcula todo, leaderstats |
| ClientUI | Cliente | Crea la UI, anima el lanzamiento y pide acciones al servidor |

## Remotes
| Nombre | Tipo | Dirección | Argumentos | Devuelve |
|---|---|---|---|---|
| `Train` | RemoteEvent | C→S | `statName` | — |
| `Throw` | RemoteFunction | C→S | — | resultado del lanzamiento |
| `Rebirth` | RemoteFunction | C→S | — | `ok, mensaje` |
| `EquipPet` | RemoteFunction | C→S | `petId` | `ok` |
| `SetBiome` | RemoteFunction | C→S | `biomeId` | `ok` |
| `GetData` | RemoteFunction | C→S | — | snapshot |
| `DataUpdated` | RemoteEvent | S→C | snapshot | — |

## Datos guardados por jugador
```lua
{
  Fuerza = 0, Agilidad = 0, Dureza = 0,
  Rebirths = 0, BestHeight = 0, TotalThrows = 0,
  Biome = "Pradera",
  Pets = { { id = "GUID", name = "Conejo" }, ... },
  Equipped = { "GUID", ... },
}
```
- DataStore: `PlayerData_v1`, clave `u_<UserId>`.
- Si añades campos nuevos, `reconcile()` los rellena en los jugadores antiguos.
- Para resetear a todo el mundo, cambia `v1` por `v2`.

## Snapshot (lo que recibe el cliente)
Los datos guardados más los derivados: `Height`, `BreakFactor`, `Luck`, `Cooldown`, `TrainMult`, `RebirthCost` y `Unlocked`.

## Seguridad
- El cliente **nunca** decide números. Solo pide acciones.
- Hay cooldowns de entreno y de lanzamiento en el servidor.
- Se validan los tipos de los argumentos (`typeof(...) == "string"`) y que el jugador tenga la mascota o el bioma.
- Si falla la carga de datos → **kick**, para no sobrescribir datos buenos con datos vacíos.

## Deuda técnica conocida
- Sin session-locking: si alguien entra en dos servidores a la vez podría perder progreso. Más adelante se puede usar ProfileStore.
- `DataUpdated` manda el inventario entero en cada clic de entreno. Con 100 mascotas no pasa nada, pero conviene separar los mensajes si crece.
- La UI está hecha por código y es provisional.
