# Islote

Mascotas de píxeles que corretean por la isla dinámica del iPhone. Gratis, sin cuentas y sin anuncios.

- Seis mascotas propias: Bruma, Charco, Miga, Nube, Salitre y Trufa.
- Corretean por la isla entera, de punta a punta, y se esconden cuando otra app la usa.
- Tres movimientos (corretea, en el sitio, duerme) y tres velocidades.
- Sube una foto o un GIF y se convierte en mascota.

Hace falta un iPhone con isla dinámica y iOS 17 o posterior.

## Instalarla

La guía para el iPhone está en `web/guia.html`. Cada cambio en `main` se compila solo en GitHub y se publica en Releases para SideStore. Para compilarla tú, con un Mac:

1. Instala Xcode desde la App Store del Mac y ábrelo una vez.
2. Abre `ios/Islote.xcodeproj`.
3. En **Signing & Capabilities**, elige tu cuenta en **Team**, en los dos objetivos: `Islote` e `IsloteWidget`. Si dice que el identificador ya existe, cambia `com.kyeven.islote` por uno tuyo; el del widget tiene que ser el mismo acabado en `.widget`.
4. Conecta el iPhone, elígelo arriba y pulsa el botón de reproducir. La primera vez, el iPhone pide activar el modo desarrollador (Ajustes > Privacidad y seguridad) y confiar en tu cuenta (Ajustes > General > VPN y gestión de dispositivos).

Con una cuenta de Apple gratuita, la app caduca a los 7 días: se renueva repitiendo el paso 4.

## Usarla

Elige una mascota, pulsa **Soltar en la isla** y sal a la pantalla de inicio: mientras la app está abierta, iOS no enseña su mascota en la isla. A las 8 horas iOS la retira. Para renovarla sola, crea en Atajos una automatización a una hora fija con la acción **Soltar mascota en la isla**. También hay **Recoger mascota de la isla**.

## Añadir una mascota

Crea un archivo en `mascotas/`, por ejemplo `mascotas/pulpo.txt`, y ejecuta `python3 herramientas/generar.py`. Lo más fácil es copiar una que ya exista. El formato:

```
nombre Pulpo
animal Pulpo
color M #A06BFF            una letra por color, 15 como mucho

pieza cuerpo 0             nombre y fila en la que empieza (hay 16)
....MMMMMM..........       filas de 20 caracteres; el punto es transparente
                           una línea vacía cierra la pieza
corre cuerpo+a cuerpo+b cuerpo+a cuerpo+c      4 cuadros: piezas una encima de otra
salto 1 0 1 0                                  cuántas filas sube en cada uno
quieto cuerpo+a cuerpo+b                       2 cuadros
duerme cuerpo+a cuerpo+b                       2 cuadros
```

La mascota mira a la derecha. El fondo de la isla es negro: evita los contornos oscuros. No copies personajes de otros: solo dibujos tuyos.

## Tener tu propio catálogo

`python3 servidor.py 4920` sirve la carpeta `web/`: una página para ver las mascotas y `mascotas.json`. Publícala con HTTPS y pon su dirección en la app (botón del servidor): traerá las mascotas nuevas sin reinstalarla.
