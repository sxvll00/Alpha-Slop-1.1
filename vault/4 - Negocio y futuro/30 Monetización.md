---
tags: [juego-lanzamiento, negocio]
estado: borrador v0.1
---
# 30 Monetización
↑ [[00 Índice]]

> ✅ **Auto-Entrenar** y **Auto-Lanzar** ya están programados ([[44 Auto-entrenar y auto-lanzar]]). Solo falta poner sus IDs. El resto es una propuesta.

## Gamepasses (pago único)
| Gamepass | Efecto | Precio orientativo |
|---|---|---|
| x2 Stats | Duplica el [[04 Fórmulas#Multiplicador de entreno\|entreno]] | 199 R$ |
| x2 Suerte | Suerte ×2 aplicada después del tope | 249 R$ |
| +2 huecos de mascota | Puedes equipar 5 en vez de 3 | 149 R$ |
| Auto-Lanzar | Lanza solo al acabar el cooldown | 299 R$ |
| Auto-Entrenar | Entrena solo la stat que elijas | 249 R$ |
| Lanzamiento rápido | −50 % de cooldown | 129 R$ |
| Inventario VIP | 300 mascotas en vez de 100 | 99 R$ |

## Developer Products (consumibles)
- Poción de suerte ×2 / ×3 (15 min)
- Poción de entreno ×2 (15 min)
- Saltar rebirth (paga el coste del siguiente rebirth)
- Huevo premium del bioma, con más probabilidad de Legendario o más

## Otros
- Pase de temporada con mascotas exclusivas por bioma.
- Códigos promocionales (pociones gratis) para atraer jugadores.

## Principios
- Que nadie pueda **comprar el primer puesto** del leaderboard de récord, o tener un leaderboard aparte sin gamepasses.
- Todo lo de pago tiene que poder conseguirse también jugando, aunque sea más lento. Las excepciones son los cosméticos y los autos.

## Implementación (cuando toque)
- `MarketplaceService:UserOwnsGamePassAsync` al entrar, y guardar en caché.
- `ProcessReceipt` para los productos, de forma **idempotente** (guardar los recibos procesados en el DataStore).
