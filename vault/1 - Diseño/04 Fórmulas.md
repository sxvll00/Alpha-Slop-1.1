---
tags: [juego-lanzamiento, diseño]
estado: borrador v0.1
---
# 04 Fórmulas
↑ [[00 Índice]] · Código: [[22 Formulas (código)]] · Números: [[21 Config (código)]]

Todas las ecuaciones del juego en un solo sitio.

## Altura
$$\text{Altura} = 10 \cdot (1+F)^{0.6} \cdot \left(1 + \frac{A}{A+500}\right) \cdot \text{aleatorio}(0.85,\ 1.15)$$
- F = Fuerza, A = Agilidad.
- El exponente 0,6 hace que duplicar la Fuerza dé un ×1,52 de altura.

## Rotura
$$\text{Rotura} = 1 + \frac{\sqrt{D}}{20}$$
- D = Dureza.

## Puntuación
$$\text{Puntuación} = \text{Altura} \times \text{Rotura}$$

## Suerte
$$\text{Suerte} = \text{clamp}\left(\sqrt{\frac{\text{Puntuación}}{\text{reqAltura}}},\ 0.3,\ 4\right)$$
- `reqAltura` es la altura "justa" del bioma actual (ver [[10 Biomas (índice)]]).
- La raíz cuadrada hace que para tener suerte ×2 necesites 4 veces la puntuación justa, y para ×4 (el tope), 16 veces.

## Peso de cada mascota
$$\text{peso} = \text{peso\_base} \cdot \text{Suerte}^{\,\text{tier} \cdot 0.7}$$
- Los tiers son: Común 0, Raro 1, Épico 2, Legendario 3, Mítico 4 y Secreto 5.
- El peso de las Comunes no cambia con la suerte. El resto sube, y cuanto más alto el tier, más sube.
- Probabilidad = peso / suma de pesos.

## Objeto lanzable
- La altura se multiplica por `objeto.height` (de ×1 a ×1,75).
- La suerte se multiplica por `objeto.luck` (de ×1 a ×2) **después** del tope.
- Ver [[42 Objetos lanzables y monedas]].

## Monedas
$$\text{Monedas} = \max\left(1,\ \lfloor\sqrt{\text{Puntuación}}\rfloor\right)$$

## Cooldown de lanzamiento
$$\text{CD} = \max\left(0.6,\ \frac{3}{1 + \sqrt{A}/10}\right)$$
- Con Agilidad 0 son 3 s, con 100 son 1,5 s, y con 1.600 o más llega al mínimo de 0,6 s.

## Multiplicador de entreno
$$\text{Mult} = (1 + 0.5 \cdot \text{rebirths}) \cdot \left(1 + \sum(\text{mult\_mascota} - 1)\right)$$
- Los bonus de las mascotas se **suman**, no se multiplican entre sí. Así se evita que los números exploten.
- Ejemplo: 2 rebirths y 3 mascotas de ×1,6 → `2 · (1 + 1,8) = ×5,6`.

## Ganancia por clic
$$\text{Ganancia} = \text{base} \cdot \text{Mult} \cdot \text{Mult\_zona}$$
- `Mult_zona` = 0 fuera de zona, 1 dentro de la zona de esa stat y 1,3 usando un aparato ([[40 Zonas de entrenamiento]]).
- Las mascotas doradas cuentan con `mult × 1,5` ([[41 Fusión de mascotas]]).

## Coste de rebirth
$$\text{Coste} = 1000 \cdot 2.5^{\text{rebirths}}$$
Se paga con stats totales (Fuerza + Agilidad + Dureza).

## Parámetros que se pueden tocar
| Parámetro | Dónde | Valor | Efecto si lo subes |
|---|---|---|---|
| Exponente de Fuerza | `Formulas.Height` | 0,6 | Progreso más rápido entre biomas |
| `LuckPower` | `Config.Luck` | 0,7 | Rarezas altas más fáciles |
| `MaxLuck` | `Config.Luck` | 4 | Se puede farmear más tiempo un bioma viejo |
| `MinLuck` | `Config.Luck` | 0,3 | Menos castigo por ir infra-nivelado |
| `MultPerRebirth` | `Config.Rebirth` | 0,5 | Rebirths más valiosos |
| `Growth` | `Config.Rebirth` | 2,5 | Rebirths más caros |
