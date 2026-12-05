# Juego de lanzamiento: documento de diseño (v0.1)

## 1. Idea en una frase
Entrenas tus stats, lanzas un objeto hacia arriba, y cuanto más alto sube y más fuerte se rompe al caer, más probable es que suelte una mascota rara. Las mascotas te hacen entrenar más rápido, así que lanzas más alto y desbloqueas biomas nuevos con mascotas mejores.

## 2. Bucle de juego
1. **Entrenar** (clic en Fuerza / Agilidad / Dureza): sube stats, multiplicado por rebirths y mascotas equipadas.
2. **Lanzar**: el servidor calcula la altura y la rotura, decide la suerte y tira la tabla de mascotas del bioma actual.
3. **Equipar** las mejores mascotas (máx. 3): suben el multiplicador de entrenamiento.
4. **Récord de altura**: desbloquea el siguiente bioma.
5. **Rebirth**: reinicia las stats y da +50 % permanente al entrenamiento. Conservas las mascotas, el récord y los biomas.

## 3. Qué hace cada stat
| Stat | Efecto principal | Efecto secundario |
|---|---|---|
| Fuerza | Altura del lanzamiento (`10 · (1+F)^0.6`) | Es la que más pesa en el leaderboard |
| Agilidad | Hasta x2 de altura (`1 + A/(A+500)`, con rendimiento decreciente) | Reduce el tiempo entre lanzamientos (3 s, mínimo 0,6 s) |
| Dureza | Factor de rotura (`1 + √D / 20`) | Explosión más grande al romperse |

## 4. Fórmulas (en `Formulas.lua`)
- **Altura** = `10 · (1+Fuerza)^0.6 · (1 + Agi/(Agi+500)) · aleatorio(0.85–1.15)`
- **Puntuación** = `Altura · Rotura`
- **Suerte** = `√(Puntuación / reqAltura del bioma)`, limitada entre 0,3 y 4
- **Peso de cada mascota** = `peso_base · Suerte^(tier · 0,7)`. Los tiers son Común 0, Raro 1, Épico 2, Legendario 3, Mítico 4 y Secreto 5. Con más suerte crecen sobre todo los pesos de las rarezas altas.
- **Multiplicador de entrenamiento** = `(1 + 0,5·rebirths) · (1 + Σ(mult_mascota − 1))`
- **Coste de rebirth** = `1000 · 2,5^rebirths` en stats totales

### Probabilidades de ejemplo (tabla de Pradera)
| Tu puntuación frente a la que pide el bioma | Suerte | Raro | Épico | Legendario | Mítico |
|---|---|---|---|---|---|
| 0,2x (te falta poder) | 0,45 | 1/21 | 1/196 | 1/1.289 | 1/11.318 |
| 1x (nivel justo) | 1,0 | 1/12 | 1/67 | 1/250 | 1/1.250 |
| 3x | 1,73 | 1/9 | 1/33 | 1/84 | 1/286 |
| 16x o más (tope) | 4,0 | 1/6 | 1/13 | 1/18 | 1/34 |

El tope de suerte hace que quedarte en un bioma fácil siga siendo útil para completar la colección, pero que convenga más avanzar, porque las mascotas del siguiente bioma multiplican mucho más.

## 5. Biomas
| Bioma | Se desbloquea con récord de | Altura "justa" | Mascota top |
|---|---|---|---|
| Pradera | 0 m | 50 | Trébol Vivo (Mítico, x2,2) |
| Desierto | 300 m | 400 | Faraón Momia (Mítico, x3,5) |
| Tundra | 2.500 m | 3.000 | Mamut Eterno (Mítico, x7) |
| Volcán | 20.000 m | 25.000 | Titán Magma (Mítico, x16) |
| Cosmos | 200.000 m | 250.000 | ??? (Secreto, x100) |

Referencia de ritmo: con Fuerza 300 se llega a unos 300 m (Desierto), con 10.000 a unos 2.500 m (Tundra) y con 10 millones a unos 160.000 m. Los multiplicadores de mascotas y rebirths son los que hacen alcanzables esas cifras.

Para añadir un bioma basta con añadir una entrada en `Config.Biomes`. El código no se toca.

## 6. Sistemas extra (programados en la v0.2)
- **Zonas de entrenamiento** (×3, ×15 y ×80 según la zona), en `Config.TrainingZones`.
- **Fusión**: 5 mascotas iguales se convierten en 1 Dorada con ×1,5.
- **Objetos lanzables** que se compran con monedas: Huevo → Caja → Cofre → Huevo Dorado → Meteorito. Suben la altura y la suerte.
- **Leaderboard global** de récord de altura (OrderedDataStore, cartel en el mapa).
- **Auto-Entrenar y Auto-Lanzar** con gamepass. Si el ID está a 0, son gratis para probar.

## 7. Monetización típica del género
- Gamepasses: x2 Stats, x2 Suerte, +2 huecos de mascota, Auto-Lanzar, Lanzamiento rápido (−50 % cooldown) e inventario VIP.
- Developer Products: pociones de suerte temporales (x2/x3 durante 15 min), saltar al siguiente rebirth y huevos premium.
- Pase de temporada con mascotas exclusivas por bioma.
- Evita el pay-to-win puro en el leaderboard. Sirve separar el récord "sin gamepasses" o premiar también el tiempo jugado.

## 8. Estructura en Roblox Studio
```
ReplicatedStorage
├── Config        (ModuleScript)  ← Config.lua
├── Formulas      (ModuleScript)  ← Formulas.lua
└── Remotes       (Folder, lo crea el servidor al arrancar)
ServerScriptService
├── DataManager   (ModuleScript)  ← DataManager.lua
└── GameServer    (Script)        ← GameServer.lua
StarterPlayer
└── StarterPlayerScripts
    └── ClientUI  (LocalScript)   ← ClientUI.lua
```

### Cómo montarlo
1. Crea cada objeto con **exactamente** ese nombre y tipo (ModuleScript, Script o LocalScript) y pega dentro el contenido del archivo `.lua` correspondiente.
2. Activa **Game Settings → Security → Enable Studio Access to API Services** para que el DataStore funcione en Studio.
3. Pulsa Play. Verás las stats a la izquierda, los biomas a la derecha y los botones de entrenar y LANZAR abajo.

Toda la lógica importante (altura, drops, rebirth, desbloqueos) corre en el servidor, así que un exploiter no puede forzar mascotas desde el cliente.
