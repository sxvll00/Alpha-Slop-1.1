---
tags: [juego-lanzamiento, sistema]
estado: programado v0.2
---
# 44 Auto-entrenar y auto-lanzar
↑ [[00 Índice]] · [[30 Monetización]]

## Qué hacen
| Botón | Efecto |
|---|---|
| **Auto-Entrenar** | Rota OFF → Fuerza → Agilidad → Dureza → OFF. Entrena la stat elegida cada **0,5 s** (`Config.AutoTrainInterval`). A mano son 0,25 s, así que clicar sigue siendo más rápido. |
| **Auto-Lanzar** | ON/OFF. Lanza solo en cuanto acaba el cooldown. La animación y el popup salen igual. |

- Todo lo hace el **servidor** (un bucle cada 0,1 s), así que no depende de que el cliente haga trampas.
- El auto-entreno solo suma si estás en la [[40 Zonas de entrenamiento|zona]] de esa stat (o en uno de sus aparatos, ×1,3).
- No se guarda entre sesiones: al volver a entrar está en OFF.

## Gamepasses
En [[21 Config (código)]]:
```lua
Config.GamePasses = {
	AutoTrain = 0,
	AutoThrow = 0,
}
```
- Con **0**, la función es **gratis** para todos. Sirve para probar en Studio.
- Pon el **ID real** del gamepass y pasa a ser de pago. Si no lo tienes, al pulsar el botón te sale la compra.
- La compra se detecta al momento (`PromptGamePassPurchaseFinished`), sin tener que volver a entrar.

## Cómo crear el gamepass
1. Publica el juego.
2. Ve a create.roblox.com → tu experiencia → **Monetization → Passes** → crea "Auto-Entrenar" y ponle precio.
3. Copia el ID y pégalo en `Config.GamePasses.AutoTrain`. Lo mismo con Auto-Lanzar.
