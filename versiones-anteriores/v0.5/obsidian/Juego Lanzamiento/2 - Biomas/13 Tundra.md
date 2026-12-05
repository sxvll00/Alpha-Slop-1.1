---
tags: [juego-lanzamiento, bioma]
id: Tundra
orden: 3
desbloqueo: 2500
altura_justa: 3000
---
# Tundra

> Bioma 3 de 5. Anterior: [[12 Desierto]] · Siguiente: [[14 Volcán]]
> Vuelve al [[10 Biomas (índice)|índice de biomas]] o al [[00 Índice Lanzamiento]].

## Datos clave
| Campo | Valor |
|---|---|
| ID en código (`Config.Biomes`) | `Tundra` |
| Se desbloquea con [[07 Rebirth y progresión#Récord de altura\|récord]] de | **2.500 m** |
| Altura "justa" (`reqAltura`) | **3.000** de [[04 Fórmulas#Puntuación\|puntuación]] → [[05 Suerte y rarezas\|suerte]] = 1 |
| Puntuación para suerte máxima (x4) | **48.000** (16 × reqAltura) |

## Tabla de mascotas
| Mascota | [[05 Suerte y rarezas\|Rareza]] | Peso base | Mult. de [[06 Mascotas\|entreno]] |
|---|---|---|---|
| Pingüino | Común | 600 | x1.8 |
| Foca | Común | 300 | x1.9 |
| Lobo Ártico | Raro | 80 | x2.3 |
| Yeti | Épico | 15 | x3.0 |
| Fénix de Hielo | Legendario | 4 | x4.5 |
| Mamut Eterno | Mítico | 0.8 | x7.0 |

## Probabilidad por lanzamiento según tu suerte
Calculado con la fórmula de [[05 Suerte y rarezas]] (`peso · suerte^(tier·0,7)`).

| Mascota | Suerte 0,3 | Suerte 1 | Suerte 2 | Suerte 4 |
|---|---|---|---|---|
| Pingüino (Común) | 1/2 | 1/2 | 1/2 | 1/2 |
| Foca (Común) | 1/3 | 1/3 | 1/4 | 1/4 |
| Lobo Ártico (Raro) | 1/27 | 1/12 | 1/8 | 1/6 |
| Yeti (Épico) | 1/337 | 1/67 | 1/28 | 1/13 |
| Fénix de Hielo (Legendario) | 1/2.938 | 1/250 | 1/64 | 1/18 |
| Mamut Eterno (Mítico) | 1/34.117 | 1/1.250 | 1/196 | 1/34 |

- **Suerte 0,3** = tu puntuación es ≤ 9 % de la justa (estás infra-nivelado).
- **Suerte 1** = puntuación ≈ 3.000.
- **Suerte 4** = tope; puntuación ≥ 48.000.

## Notas de diseño
- 
