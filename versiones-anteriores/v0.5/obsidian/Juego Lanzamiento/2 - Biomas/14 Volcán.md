---
tags: [juego-lanzamiento, bioma]
id: Volcan
orden: 4
desbloqueo: 20000
altura_justa: 25000
---
# Volcán

> Bioma 4 de 5. Anterior: [[13 Tundra]] · Siguiente: [[15 Cosmos]]
> Vuelve al [[10 Biomas (índice)|índice de biomas]] o al [[00 Índice Lanzamiento]].

## Datos clave
| Campo | Valor |
|---|---|
| ID en código (`Config.Biomes`) | `Volcan` |
| Se desbloquea con [[07 Rebirth y progresión#Récord de altura\|récord]] de | **20.000 m** |
| Altura "justa" (`reqAltura`) | **25.000** de [[04 Fórmulas#Puntuación\|puntuación]] → [[05 Suerte y rarezas\|suerte]] = 1 |
| Puntuación para suerte máxima (x4) | **400.000** (16 × reqAltura) |

## Tabla de mascotas
| Mascota | [[05 Suerte y rarezas\|Rareza]] | Peso base | Mult. de [[06 Mascotas\|entreno]] |
|---|---|---|---|
| Salamandra | Común | 600 | x3 |
| Golem de Lava | Raro | 100 | x4 |
| Dragón Rojo | Épico | 18 | x6 |
| Ifrit | Legendario | 4 | x10 |
| Titán Magma | Mítico | 0.8 | x16 |

## Probabilidad por lanzamiento según tu suerte
Calculado con la fórmula de [[05 Suerte y rarezas]] (`peso · suerte^(tier·0,7)`).

| Mascota | Suerte 0,3 | Suerte 1 | Suerte 2 | Suerte 4 |
|---|---|---|---|---|
| Salamandra (Común) | 93 % | 83 % | 72 % | 1/2 |
| Golem de Lava (Raro) | 1/15 | 1/7 | 1/5 | 1/4 |
| Dragón Rojo (Épico) | 1/194 | 1/40 | 1/18 | 1/9 |
| Ifrit (Legendario) | 1/2.026 | 1/181 | 1/49 | 1/15 |
| Titán Magma (Mítico) | 1/23.534 | 1/903 | 1/149 | 1/28 |

- **Suerte 0,3** = tu puntuación es ≤ 9 % de la justa (estás infra-nivelado).
- **Suerte 1** = puntuación ≈ 25.000.
- **Suerte 4** = tope; puntuación ≥ 400.000.

## Notas de diseño
- 
