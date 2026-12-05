---
tags: [juego-lanzamiento, sistema]
estado: programado v0.4
---
# 47 Granjas de mascotas
↑ [[00 Índice]] · Mascotas: [[06 Mascotas]] · Mapa: [[50 La granja (mapa)]] · Código: [[29 PetFarms (código)]], [[24 GameServer (código)]]

Cada jugador tiene una **parcela** en la zona de abajo del mapa donde viven sus mascotas, paseando por la hierba.

## Reglas
- Al entrar al servidor te toca la **primera parcela libre** (sale un aviso: "🐾 Tu granja es la parcela N"). Al salir se libera.
- Hay `Config.PetFarm.Plots = 4` parcelas. Pon el **Max Players** del juego a 4 para que nadie se quede sin granja; si entra un quinto, juega normal pero sin parcela.
- **Aforo**: `BaseCapacity + FarmLevel × CapacityPerLevel` = **10 mascotas** de salida.
- Las mascotas de la granja son independientes de las equipadas: una mascota puede estar equipada y en la granja a la vez. De momento la granja es de exhibición (no da bonus).
- **Mascotas nuevas**: si hay hueco, entran solas en la granja (`AutoPlace = true`).
- **Primera vez** (y jugadores con datos antiguos): la granja se llena con tus 10 mejores mascotas.
- **Fusión**: las 5 mascotas fusionadas salen de la granja y la dorada entra si hay hueco.

## Cómo se usa
- Ventana **Mascotas** → botón de modo hasta **🏡 Modo: Granja** → toca una mascota para meterla o sacarla. Las que están en la granja llevan la insignia 🏡.
- También se abre la ventana con **E** en el cartel de aforo de la parcela.
- Para ir: camino verde desde el lobby, o la piedra de viaje **🐾 Mi granja**.

## Mejoras de aforo (preparadas para el futuro)
Ya están programadas pero desactivadas:
```lua
Config.PetFarm = {
	Plots = 4,
	BaseCapacity = 10,
	CapacityPerLevel = 5,
	MaxLevel = 0,          -- súbelo para activar las mejoras
	UpgradeCosts = {},     -- p.ej. { 50000, 500000, 5000000 } (monedas)
	AutoPlace = true,
}
```
- Remote `UpgradeFarm`: si `FarmLevel < MaxLevel` y tienes las monedas de `UpgradeCosts[FarmLevel + 1]`, sube un nivel (+5 de aforo). Falta ponerle un botón en la UI (por ejemplo un puesto "🏡 Ampliar granja" en el Mercado).
- `FarmLevel` se guarda en los datos del jugador, así que las mejoras se conservan.

## Datos
| Campo | Qué es |
|---|---|
| `FarmPets` | ids de las mascotas que viven en tu granja |
| `FarmLevel` | nivel de mejora de aforo (0 por ahora) |
| `FarmInit` | ya se rellenó la granja la primera vez |

## Pendiente
- [ ] Botón o puesto para comprar las mejoras de aforo.
- [ ] Que la granja dé algo (monedas pasivas por mascota, por ejemplo) o dejarla solo de exhibición.
- [ ] Modelos 3D de las mascotas (ahora son una bola del color de la rareza con su icono encima).
- [ ] Visitar la granja de otros jugadores (ya se puede andando; falta un botón).
