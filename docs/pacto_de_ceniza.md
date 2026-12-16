# Pacto de ceniza

Modo de colección y defensa automática de **La Última Puerta**, separado de la campaña. Una partida sirve para probar una pareja de bestias, decidir si merece la pena repetir con ella y abrir sobres al acabar. No se gasta esencia, no hay pagos ni se necesita conexión.

## Primera partida

1. Abre `project.godot` con Godot 4.x (probado en 4.8) y pulsa **F5**. Si aún no tienes un demonio, créalo. En el menú, a la derecha, elige **Pacto de ceniza**.
2. Pulsa **Romper el sello**. Te quedas las tres cartas, no solo una. En **Formar la guardia**, elige una bestia para el frente superior y otra para el inferior. Tizón ocupa el centro. Para cambiar el orden, quita una carta y vuelve a elegir.
3. Pulsa **Defender la Puerta**. Se encadenan tres oleadas, con el Verdugo en la última. Las bestias regresan entre oleadas, pero la Puerta conserva los daños.
4. Puedes mirar o intervenir: el **Rayo** apunta solo; clic derecho da prioridad a una zona para su siguiente descarga. Clic izquierdo lanza **Brasa** en área. Pulsa **F** para alternar velocidades, **Esc** o **Espacio** para pausar.
5. Con la victoria ganas dos sobres y abres el siguiente sello de dificultad, hasta el tercero. Si pierdes consigues uno. Abandonar no da premios. Cada partida terminada deja guardados los sobres pendientes.

## Qué probar

- **Orden:** los escuderos vienen por arriba y los ballesteros por abajo. Compara los dos órdenes de una pareja en el mismo sello.
- **Vínculos:** Horno + Ojo da alcance entre flancos a la cadena de fuego; Trueno + Ojo coordina marca y salto. Manta + Sapo reduce en un 30 % la espera de la Manta. Alacrán + Sapo suma 35 puntos de Puerta.
- **Colección:** cada sobre saca tres cartas distintas. Hasta completar el álbum siempre hay un descubrimiento. A 1, 2, 4, 7 y 11 copias acumuladas, los multiplicadores de vida y daño pasan a 1, 1,20, 1,45, 1,75 y 2,10. Se priorizan cartas por debajo del tope. Es una primera prueba de seis bestias, no una economía infinita.

## Aislamiento y pruebas

El menú crea una vista independiente. `scripts/pacto_model.gd` usa su propia instancia de `Sim`, sus oleadas de `data/pacto.json` y un álbum por personaje (`pacto.json`). Los sobres se guardan al terminar y las cartas, al abrir. No se reanuda una defensa a medias. `scripts/pacto.gd` reutiliza sprites, arena, sonidos y efectos. Las opciones de la campaña y «Continuar» siguen en el menú original. El PNG del sobre es un recurso nuevo; las bestias provienen del proyecto.

Desde la raíz del proyecto:

```sh
godot --headless --editor --import --path .
godot --headless --path . res://tests/run_scene.tscn
godot --headless --path . --script res://tests/pacto_test.gd
```

La última prueba simula las 30 parejas ordenadas en el primer sello y pasa por el menú real con un perfil temporal. Comprueba también guardado y recarga, sobres pendientes, derrota, victoria, afinidades y regreso a la campaña. Con semilla 99, sin Brasa ni prioridad manual y todas las cartas a nivel 1, se observaron 21 victorias y 9 derrotas: **no es una estimación del porcentaje de victorias de jugadores**. Antes de ampliar el álbum conviene comparar más semillas por pareja, medir el efecto de Brasa y comprobar si invertir el orden evita o provoca un cuello de botella en el tercer frente.
