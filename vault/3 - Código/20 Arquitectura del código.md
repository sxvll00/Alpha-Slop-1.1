---
tags: [juego-lanzamiento, código]
estado: borrador v0.1
---
# 20 Arquitectura del código
↑ [[00 Índice]] · Montaje: [[26 Cómo montarlo en Studio]]

## Árbol en Studio
- **ReplicatedStorage**
  - `Config` (ModuleScript) → [[21 Config (código)]]
  - `Formulas` (ModuleScript) → [[22 Formulas (código)]]
  - `Remotes` (Folder, lo crea el servidor)
- **ServerScriptService**
  - `DataManager` (ModuleScript) → [[23 DataManager (código)]]
  - `MapBuilder` (ModuleScript) → [[28 MapBuilder (código)]]
  - `PetFarms` (ModuleScript) → [[29 PetFarms (código)]]
  - `GameServer` (Script) → [[24 GameServer (código)]]
- **StarterPlayer → StarterPlayerScripts**
  - `ClientUI` (LocalScript) → [[25 ClientUI (código)]]

## Quién hace qué
| Script | Lado | Responsabilidad |
|---|---|---|
| Config | Compartido | Todos los números de balance (stats, biomas, mascotas, rarezas, suerte) |
| Formulas | Compartido | Funciones puras: altura, rotura, suerte, tirar mascota, abreviar números |
| DataManager | Servidor | Cargar y guardar en DataStore, autosave, BindToClose |
| MapBuilder | Servidor | Construye el mapa por zonas: lobby, mercado, entrenamiento (con los aparatos) y granjas |
| PetFarms | Servidor | Reparte las parcelas y dibuja las mascotas de cada granja |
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
| `FusePet` | RemoteFunction | C→S | `petName` | `ok, mensaje` |
| `BuyThrowable` | RemoteFunction | C→S | — | `ok, mensaje` |
| `SetAuto` | RemoteFunction | C→S | `"Train"`, stat o nil / `"Throw"`, bool | `ok, mensaje` |
| `DataUpdated` | RemoteEvent | S→C | snapshot | — |
| `ThrowResult` | RemoteEvent | S→C | resultado (auto-lanzar) | — |
| `LeaveActivity` | RemoteEvent | C→S | — (salir del aparato) | — |
| `ToggleFarmPet` | RemoteFunction | C→S | `petId` (meter/sacar de la granja) | `ok, mensaje` |
| `UpgradeFarm` | RemoteFunction | C→S | — (mejora de aforo, desactivada) | `ok, mensaje` |
| `Notify` | RemoteEvent | S→C | texto (aviso en pantalla) | — |

## Cosas que crea el servidor en el mundo
- `workspace.Map`: el mapa por zonas, con `Map.Equipment` (aparatos), `Map.Teleports` (piedras de viaje), los puestos del Mercado y `Map.Granjas` (parcelas) → [[50 La granja (mapa)]]
- Atributo `FarmPlot` en el jugador: número de su parcela ([[47 Granjas de mascotas]])
- Atributo `Activity` en el jugador: nombre del aparato que está usando (el cliente lo lee para animarlo)
- `workspace.LeaderboardGlobal`: cartel con el top 10 → [[43 Leaderboard global]]

## Datos guardados por jugador
```lua
{
  Fuerza = 0, Agilidad = 0, Dureza = 0,
  Rebirths = 0, BestHeight = 0, TotalThrows = 0,
  Biome = "Pradera",
  Pets = { { id = "GUID", name = "Conejo" }, ... },
  Equipped = { "GUID", ... },
  Coins = 0, ThrowableLevel = 1,
  FarmPets = { "GUID", ... }, FarmLevel = 0, FarmInit = true,
}
-- Pets puede llevar golden = true (ver Fusión)
```
- DataStore: `PlayerData_v1`, clave `u_<UserId>`.
- Si añades campos nuevos, `reconcile()` los rellena en los jugadores antiguos.
- Para resetear a todo el mundo, cambia `v1` por `v2`.

## Snapshot (lo que recibe el cliente)
Los datos guardados más `Throwable`, `NextThrowable`, `AutoTrain` y `AutoThrow`, y los derivados: `Height`, `BreakFactor`, `Luck`, `Cooldown`, `TrainMult`, `RebirthCost` y `Unlocked`, y de la granja: `FarmPets`, `FarmCapacity`, `FarmLevel` y `FarmPlot`.

## Seguridad
- El cliente **nunca** decide números. Solo pide acciones.
- Hay cooldowns de entreno y de lanzamiento en el servidor.
- Se validan los tipos de los argumentos (`typeof(...) == "string"`) y que el jugador tenga la mascota o el bioma.
- Si falla la carga de datos → **kick**, para no sobrescribir datos buenos con datos vacíos.

## Deuda técnica conocida
- Sin session-locking: si alguien entra en dos servidores a la vez podría perder progreso. Más adelante se puede usar ProfileStore.
- `DataUpdated` manda el inventario entero en cada clic de entreno. Con 100 mascotas no pasa nada, pero conviene separar los mensajes si crece.
- La UI está hecha por código y es provisional.
