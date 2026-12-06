---
tags: [juego-lanzamiento, sistema]
estado: programado v0.3
---
# 40 Zonas de entrenamiento
↑ [[00 Índice]] · Stats: [[02 Stats]] · Mapa: [[50 La granja (mapa)]] · Código: [[24 GameServer (código)]], [[28 MapBuilder (código)]]

> [!info] v0.3: sustituye a las plataformas de neón ×3/×15/×80 de la v0.2.

## Reglas
| Dónde estás | Qué gana cada clic |
|---|---|
| Fuera de cualquier zona | **Nada** |
| De pie dentro de la zona de una stat | `+1 × Mult` de esa stat |
| Usando un aparato de esa zona | `+1 × Mult × 1,3` |

- `Mult` = rebirths × mascotas equipadas ([[06 Mascotas]], [[07 Rebirth y progresión]]). Sin rebirths ni mascotas, el clic da exactamente **+1** (o **+1,3** en un aparato).
- Para entrenar basta con **hacer clic (o tocar) en cualquier parte del mundo**. La stat la decide la zona en la que estás. Las tarjetas de stats de la izquierda también entrenan, pero solo la de tu zona (la tarjeta activa brilla en dorado).
- Fuera de zona sale el aviso "📍 Entra en una zona de entrenamiento para farmear".

## Aparatos (×1,3)
1. Acércate y pulsa **E** en el cartel del aparato.
2. Tu personaje se queda fijo haciendo la actividad, con una animación en bucle.
3. Cada clic hace una repetición (subes en la dominada, la barra sube, el Maestro te da con el bastón...) y sale un "+1,3" flotante.
4. Sigues ahí hasta que pulsas **🚪 Salir** o la tecla **Espacio**. Al morir o reaparecer también se sale.
- Cada aparato lo usa una sola persona a la vez (su cartel desaparece mientras está ocupado).

| Zona | Aparatos |
|---|---|
| 💪 Gimnasio de la Granja (Fuerza) | 2 barras de dominadas, press de banca, neumático de tractor |
| ⚡ Pista de Agilidad (Agilidad) | 2 cintas de correr, 2 esterillas de yoga, escalera de agilidad |
| 🛡️ Cascada del Maestro (Dureza) | meditar bajo la cascada grande, roca de meditación, el Maestro del bastón, tronco de golpes |

## Dónde están (v0.4)
Las tres zonas están juntas en la **Zona de Entrenamiento**, a la derecha del mapa ([[50 La granja (mapa)]]): entrando desde el lobby, la 🛡️ cascada queda al fondo en el centro, el 💪 gimnasio a la izquierda y la ⚡ pista de agilidad a la derecha. La plaza de entrada no es zona: ahí los clics no dan nada.

## Configuración
- `Config.Zones`: nombre, icono, centro y tamaño de cada zona (rectángulos).
- `Config.Training = { ClickGain = 1, EquipmentMult = 1.3, EquipmentRange = 10 }`.
- `Formulas.ZoneAt(posición)` devuelve la stat de la zona o `nil`.
- El servidor valida todo: comprueba la zona con la posición real del personaje y que sigues junto al aparato.
- [[44 Auto-entrenar y auto-lanzar|Auto-Entrenar]] sigue la misma regla: solo suma si estás en la zona o en un aparato de esa stat.

## Pendiente
- [ ] Decidir si los rebirths y las mascotas siguen multiplicando el clic o si el clic es siempre +1 fijo.
- [x] v0.7: las zonas de cada isla multiplican el clic (`Config.Mundos[x].trainMult`): Desierto ×3, Tundra ×15, Volcán ×80, Cosmos ×400. Recupera la idea de la v0.2 para que el ritmo no se haga eterno desde la Tundra.
- [ ] Animaciones propias para cada aparato (ahora se reutilizan las de Roblox: correr, trepar, sentarse).
