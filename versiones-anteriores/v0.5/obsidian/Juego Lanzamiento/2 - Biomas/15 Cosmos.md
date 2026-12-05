---
tags: [juego-lanzamiento, bioma]
id: Cosmos
orden: 5
desbloqueo: 200000
altura_justa: 250000
---
# Cosmos

> Bioma 5 de 5. Anterior: [[14 Volcán]] · Siguiente: — (último bioma)
> Vuelve al [[10 Biomas (índice)|índice de biomas]] o al [[00 Índice Lanzamiento]].

## Datos clave
| Campo | Valor |
|---|---|
| ID en código (`Config.Biomes`) | `Cosmos` |
| Se desbloquea con [[07 Rebirth y progresión#Récord de altura\|récord]] de | **200.000 m** |
| Altura "justa" (`reqAltura`) | **250.000** de [[04 Fórmulas#Puntuación\|puntuación]] → [[05 Suerte y rarezas\|suerte]] = 1 |
| Puntuación para suerte máxima (x4) | **4.000.000** (16 × reqAltura) |

## Tabla de mascotas
| Mascota | [[05 Suerte y rarezas\|Rareza]] | Peso base | Mult. de [[06 Mascotas\|entreno]] |
|---|---|---|---|
| Alien | Común | 600 | x6 |
| Cometa | Raro | 100 | x9 |
| Nebulosa | Épico | 18 | x14 |
| Agujero Negro | Legendario | 4 | x25 |
| Dios Estelar | Mítico | 0.8 | x45 |
| ??? | Secreto | 0.002 | x100 |

## Probabilidad por lanzamiento según tu suerte
Calculado con la fórmula de [[05 Suerte y rarezas]] (`peso · suerte^(tier·0,7)`).

| Mascota | Suerte 0,3 | Suerte 1 | Suerte 2 | Suerte 4 |
|---|---|---|---|---|
| Alien (Común) | 93 % | 83 % | 72 % | 1/2 |
| Cometa (Raro) | 1/15 | 1/7 | 1/5 | 1/4 |
| Nebulosa (Épico) | 1/194 | 1/40 | 1/18 | 1/9 |
| Agujero Negro (Legendario) | 1/2.026 | 1/181 | 1/49 | 1/15 |
| Dios Estelar (Mítico) | 1/23.534 | 1/904 | 1/149 | 1/28 |
| ??? (Secreto) | 1/21.866.097 | 1/361.401 | 1/36.800 | 1/4.304 |

- **Suerte 0,3** = tu puntuación es ≤ 9 % de la justa (estás infra-nivelado).
- **Suerte 1** = puntuación ≈ 250.000.
- **Suerte 4** = tope; puntuación ≥ 4.000.000.

## Notas de diseño
- 
