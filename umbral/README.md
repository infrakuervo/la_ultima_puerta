# La Última Puerta · Umbral sin fin

Prueba jugable independiente del nuevo enfoque incremental; no sustituye Primer asedio ni Pacto de ceniza, no se conecta a servicios externos y no incluye pagos. Abre **este** `project.godot` con Godot 4.8 y pulsa **F5**. Usa un archivo propio `umbral_incremental.json` en la carpeta de usuario de este proyecto.

## Cómo se juega

1. **Defender la Puerta**. Abre con un clic el sobre inicial que verás a la derecha y un poco por debajo de la Puerta. Se muestran tres cartas y aparecen sus bestias en ese punto, sin interrumpir la defensa.
2. **Ataca con la Garra** moviendo el ratón sobre los invasores. No hay que pulsar ni arrastrar. Las bestias funcionan solas: el Alacrán, la Manta y el Trueno persiguen a sus blancos cerca del punto de invocación; el Ojo es un vigía fijo. Escudos y Guardián pueden herirlas en combate.
3. **Compra sobres con monedas.** En el siguiente intento elige dónde dejar el paquete y haz clic sobre él para romper el sello; los nuevos sobres se pueden comprar también durante el combate. Coloca en espacio libre, lejos de la Puerta y separado de otros sobres o bestias. Una carta con **Lustre** tiene un 34 % más de vida y daño.
4. **Gasta Maestría entre intentos.** El árbol separa defensa básica y mejoras de bestias, y contiene el álbum. Tras la primera defensa puedes comprar una mejora aunque hayas perdido y no hayas abierto el sobre. Los encargos también dejan una pequeña renta permanente.
5. **Supera al Guardián.** Entra a partir de los 38 s, sin cargar un nivel aparte. El Abismo abre permanentemente: cada sobre trae dos bestias y un Tomo de Brasa. El Tomo ataca el lugar en tres pulsos, no ocupa plaza. No desperdicies el hechizo abriendo el sobre lejos de enemigos. Tras el Guardián puedes seguir jugando o cerrar y cobrar.

Arena continua de **2880 × 2080**, Puerta central y presión radial. La vista inicial enfoca una zona ancha con cuatro frentes visibles. **Rueda**: zoom. **WASD/flechas** o arrastre con botón central: cámara. **H**: centrar. También puedes pulsar el minimapa. **Esc**: pausa o cancela colocar un sobre. **T**: árbol, fuera de combate. Cuando aparezca la franja de dones puedes escoger uno, sin que se frene el juego.

## Qué se conserva y qué se rehace

Se conservan dirección visual infernal, la marca de los personajes y los sobres ilustrados. Son nuevos el combate radial continuo, economía, progresión, cámara, IA y guardado. No se usa la simulación por carriles ni se elige guardia de dos plazas. El arte del mapa, enemigo y unidades sobre campo es de prototipo: prioriza lectura del combate, no acabado definitivo.

No se pretende reproducir las cifras, la distribución de cartas o los héroes de otro juego. Esta primera prueba tiene un solo Guardián, dos niveles de sobre, seis bestias y un Tomo, no capítulos con reglas propias ni metaprogresión final.

## Pruebas

```sh
godot --headless --editor --import --path .
godot --headless --path . --script res://test.gd
```

El recorrido está automatizado con semillas fijas: sobre inicial, invocación y movimiento, daño y derrotas, recompensas que permiten comprar sin apuntar, compra/guardado de Maestría, colocación libre, Guardián alcanzable usando estadísticas normales, desbloqueo del segundo sobre y funcionamiento del Tomo. Cubre también los clics sobre la escena principal, zoom, recompensas y las pestañas de Maestría y Álbum. Los tiempos de agentes que apuntan algorítmicamente sirven para calibrar, no estiman resultados humanos.
