<div align="center">

<img src="docs/images/icon.png" width="112" alt="">

# Titron

**Traducción en tiempo real con IA, en subtítulos para Mac**

Subtítulos en español para lo que se dice en inglés, gratis y en tu Mac.<br>
Las redes neuronales funcionan en tu propio equipo y el sonido no se envía a ninguna parte.

[English](README.md) | Español | [Português](README.pt-BR.md) | [Русский](README.ru.md)

**[Descargar para macOS](../../releases/latest)** | [titron.app](https://titron.app/es/)

<img src="docs/images/call-es.webp" width="860" alt="Una llamada en grupo y, debajo, la ventana de subtítulos: dos frases en español con el texto en inglés debajo de cada una">

</div>

Titron escucha el sonido de tu Mac y muestra la traducción sobre las demás ventanas mientras la persona todavía habla. Sirve cualquier app con sonido: Zoom, Teams, Meet, un navegador o un reproductor de video.

## Por qué Titron

- **Gratis.** Sin suscripción, sin cuenta, sin anuncios y de código abierto.
- **Todo en tu Mac.** Ningún bot se une a la llamada. Una vez descargadas las redes neuronales, la traducción funciona sin internet.
- **Rápido.** La traducción aparece entre 0,6 y 0,7 s después de cada palabra, y la versión final, 0,9 s después del final de la frase. [Mediciones](docs/BENCHMARKS.md)
- **Redes neuronales elegidas a partir de mediciones.** Comparamos 12 modelos de reconocimiento del habla y 13 de traducción, y elegimos por precisión, velocidad, memoria y licencia. [Todos los modelos](docs/MODELS.md)
- **Distingue las voces.** Si guardas las transcripciones, cada persona tiene una línea de su propio color.
- **Puede quedarse siempre activado.** Tras 5 minutos sin que nadie hable, Titron libera memoria: ocupa menos de 1 GB en lugar de 6. Con la siguiente frase, la traducción continúa sola.
- **Los términos se quedan en inglés.** Redis sigue siendo Redis, y puedes cambiar la lista.

## Tres formas de usarlo

### Una llamada de trabajo

<img src="docs/images/column-es.webp" width="400" alt="Subtítulos en columna: frases en español con el inglés debajo de cada una y una línea de color para cada voz">

Ves qué se dijo y dónde termina una persona y empieza otra. Puedes guardar la conversación en un archivo de texto, junto con tus propias palabras.

### Una entrevista técnica

<img src="docs/images/interview-es.webp" width="720" alt="El código a la izquierda, el entrevistador a la derecha y, debajo, sus preguntas en español">

La pregunta en inglés está debajo de la traducción, así que es fácil verificar que la entendiste bien. Titron solo traduce y no sugiere respuestas. Si las reglas de la entrevista lo exigen, di que usas subtítulos.

### Películas, videos y clases

<img src="docs/images/film-es.webp" width="720" alt="Una película a pantalla completa con los subtítulos sobre la imagen">

Los subtítulos se mantienen sobre un video a pantalla completa, aunque este no tenga los suyos. Desplázalos para leer lo que te perdiste.

La llamada del principio de la página, la entrevista y la película son dibujos; las demás imágenes son reales.

## Cómo se ve

<table>
<tr>
<td><img src="docs/images/bar-es.webp" alt="Subtítulos en barra: frases en español y una línea en inglés"><br><br>Los subtítulos son una barra en la parte inferior o una columna a un lado. En la última frase, las palabras grises todavía cambian y las blancas ya son casi definitivas.</td>
<td width="42%"><img src="docs/images/settings-es.webp" alt="Los ajustes: el idioma, el modelo de traducción, los términos y las transcripciones"></td>
</tr>
</table>

## Instalación

Necesitas un equipo Mac con chip de Apple (M1 o posterior), macOS 26 o posterior, 16 GB de memoria y hasta 5,6 GB en el disco.

1. Descarga el DMG de la [última versión](../../releases/latest), ábrelo y arrastra Titron a Aplicaciones.
2. Abre Titron. macOS lo bloqueará, porque la app no está verificada por Apple.
3. Abre Ajustes del Sistema (Configuración del Sistema en Latinoamérica), ve a «Privacidad y seguridad», desplázate hacia abajo y haz clic en «Abrir igualmente» («Abrir de todos modos» en Latinoamérica).
4. En la ventana de Titron, revisa el idioma de la traducción y haz clic en «Descargar». Cuando los modelos (las redes neuronales) estén listos, la traducción empezará sola.
5. Permite la grabación de audio cuando macOS lo pida.

Titron está en la barra de menús y no tiene icono en el Dock. Busca las versiones nuevas por sí mismo y solo las descarga cuando haces clic.

## Uso

- <kbd>⌃</kbd><kbd>⌘</kbd><kbd>M</kbd> activa y desactiva la traducción desde cualquier app.
- La ventana de subtítulos se puede mover y cambiar de tamaño, y su texto se puede desplazar. Con un clic derecho se abre el menú.
- **«Sonido de las apps»** en el menú: desmarca las que no quieras traducir, por ejemplo, un reproductor de música.
- **«Guardar transcripciones»** en el menú: los archivos están en la carpeta `Titron` de tu carpeta de inicio. **«Incluir tus palabras»** en los ajustes añade lo que dices por el micrófono. Pide permiso a los demás antes de guardar lo que dicen.

## Conviene saber

- Titron solo traduce del inglés, al español, al portugués de Brasil o al ruso, y solo en texto. El idioma se elige en los ajustes, y cambiarlo no requiere otra descarga.
- La interfaz está en español, inglés, portugués de Brasil y ruso. macOS la elige según el idioma del sistema.
- La traducción puede fallar en nombres, números y cuando dos personas hablan a la vez. Verifica lo importante.
- La ventana de subtítulos no se ve cuando compartes la pantalla; el menú y los ajustes, sí. Verifícalo antes en tu app de llamadas.

## Privacidad

El sonido se queda en la memoria de tu Mac. El texto solo llega al disco si activaste las transcripciones. Titron usa la red para descargar los modelos de Hugging Face y para buscar una versión nueva en GitHub una vez al día.

## Desinstalación

Sal de Titron y elimínalo de Aplicaciones. Los modelos están en `~/Library/Application Support/Titron` y las transcripciones, en `~/Titron`.

## Para desarrolladores

[Compilación](docs/BUILD.md), [arquitectura](docs/ARCHITECTURE.md), [mediciones](docs/BENCHMARKS.md), [modelos y sus licencias](docs/MODELS.md). Los documentos están en inglés.

Informa de los errores en [Issues](../../issues), sin palabras de conversaciones reales. Titron se distribuye con la licencia [GNU AGPL 3.0](LICENSE).
