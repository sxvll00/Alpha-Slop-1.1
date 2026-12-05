---
tags: [juego-lanzamiento, bioma]
id: Pradera
orden: 1
desbloqueo: 0
altura_justa: 50
---
# Pradera

> Bioma 1 de 5. Anterior: — · Siguiente: [[12 Desierto]]
> Vuelve al [[10 Biomas (índice)|índice de biomas]] o al [[00 Índice Lanzamiento]].

## Datos clave
| Campo | Valor |
|---|---|
| ID en código (`Config.Biomes`) | `Pradera` |
| Se desbloquea con [[07 Rebirth y progresión#Récord de altura\|récord]] de | **0 m** |
| Altura "justa" (`reqAltura`) | **50** de [[04 Fórmulas#Puntuación\|puntuación]] → [[05 Suerte y rarezas\|suerte]] = 1 |
| Puntuación para suerte máxima (x4) | **800** (16 × reqAltura) |

## Tabla de mascotas
| Mascota | [[05 Suerte y rarezas\|Rareza]] | Peso base | Mult. de [[06 Mascotas\|entreno]] |
|---|---|---|---|
| Conejo | Común | 600 | x1.05 |
| Pollito | Común | 300 | x1.08 |
| Zorro | Raro | 80 | x1.15 |
| Ciervo | Épico | 15 | x1.3 |
| Unicornio | Legendario | 4 | x1.6 |
| Trébol Vivo | Mítico | 0.8 | x2.2 |

## Probabilidad por lanzamiento según tu suerte
Calculado con la fórmula de [[05 Suerte y rarezas]] (`peso · suerte^(tier·0,7)`).

| Mascota | Suerte 0,3 | Suerte 1 | Suerte 2 | Suerte 4 |
|---|---|---|---|---|
| Conejo (Común) | 1/2 | 1/2 | 1/2 | 1/2 |
| Pollito (Común) | 1/3 | 1/3 | 1/4 | 1/4 |
| Zorro (Raro) | 1/27 | 1/12 | 1/8 | 1/6 |
| Ciervo (Épico) | 1/337 | 1/67 | 1/28 | 1/13 |
| Unicornio (Legendario) | 1/2.938 | 1/250 | 1/64 | 1/18 |
| Trébol Vivo (Mítico) | 1/34.117 | 1/1.250 | 1/196 | 1/34 |

- **Suerte 0,3** = tu puntuación es ≤ 9 % de la justa (estás infra-nivelado).
- **Suerte 1** = puntuación ≈ 50.
- **Suerte 4** = tope; puntuación ≥ 800.

## Notas de diseño
- 
