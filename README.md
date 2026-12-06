# Sebasgova Edición 🎬

**Autor:** Sebastián González Vanegas  
**Materia:** Lenguaje de Programación para APPs  
**Universidad:** UCC  
**Entrega:** Entrega final (Momento 3) · versión 1.0.0

## ¿De qué va esto?

Soy editor de videos freelance y la verdad tenía todo regado: los clientes por un lado, los proyectos en otro, los pagos en el banco y en PayPal, y las tareas en notas sueltas. Llegaba un punto en que no sabía bien qué tenía que entregar ni cuánta plata me debían.

Así que hice esta app para tener todo en un solo lugar. Está hecha con **Flutter y Dart** y salió de una página web que ya había hecho antes, así que las dos usan la misma información.

## ¿Qué se puede hacer?

- **Clientes:** agregarlos, buscarlos, editarlos y borrarlos.
- **Proyectos:** verlos en un tablero según en qué van (pendiente, edición, revisión, cambios, entregado).
- **Pipeline:** seguirle la pista a los posibles clientes hasta que se cierran (o no 😅).
- **Pendientes:** las tareas del día a día, con prioridad y fecha.
- **Pagos:** anotar lo que me pagan en cada proyecto y ver lo que me falta por cobrar.
- **Finanzas:** ingresos, gastos y cuánta plata tengo en cada cuenta, en pesos, dólares o euros.
- **Transferencias y comisiones:** pasar plata de una cuenta a otra, y la app descuenta sola lo que cobra PayPal o Payoneer.
- **Planes mensuales:** cuando un cliente me pide varios videos al mes, puedo llevar cada video y agruparlos en tandas.
- **Arrastrar y soltar:** dejo presionada una tarjeta y la muevo a otra etapa, así de fácil.
- **Calendario:** veo en el mes qué días tengo entregas.
- **Gráficas:** cómo me fue cada mes y de qué servicio me entra más plata.
- **Ajustes:** cambiar las etapas del tablero y las cuentas a mi gusto, y sacar una copia de seguridad.

## ¿Cómo va?

¡Terminado! Las 14 funciones que me propuse quedaron listas. En la entrega pasada iba en 8, y en esta terminé las 6 que faltaban.

## ¿Cómo la pruebo?

La forma fácil: instalar el APK en un celular Android. Si quieres verla con información de ejemplo, entra a **Ajustes > Datos de ejemplo**.

Si quieres abrirla desde el computador necesitas tener Flutter instalado, y en la carpeta del proyecto corres:

```bash
flutter pub get
flutter run
```

Para sacar el APK:

```bash
flutter build apk --release
```

## ¿Cómo está organizado el código?

- **models:** cómo se guarda cada cosa (clientes, proyectos, pagos, videos...).
- **screens:** las pantallas de la app.
- **forms:** los formularios para agregar y editar.
- **widgets:** piezas que se repiten en varias pantallas.
- **theme:** colores y letras (los mismos de la versión web).
- **services:** lo que guarda y organiza los datos.
- **test:** pruebas para revisar que todo funcione bien.

## ¿Dónde se guardan los datos?

En el mismo celular o navegador, así que no hace falta crear cuenta ni tener internet. Desde Ajustes puedo sacar una copia de seguridad y pasarla a la versión web.

## Pruebas

Le hice 30 pruebas a la app para revisar que los cálculos de plata, los formularios, la navegación y el guardado funcionen bien. Gracias a eso encontré y arreglé un par de errores que no había visto a simple vista. Para correrlas:

```bash
flutter test
```

## ¿Qué sigue?

Algunas ideas para más adelante: guardar todo en la nube para no perder nada si se me pierde el celular, que me avise cuando se acerca una entrega, sacar facturas en PDF y un modo claro.

## Para cerrar

Esto salió de algo que de verdad necesitaba en mi trabajo. Ya la puedo usar para organizar mis clientes, proyectos, pagos y entregas, y la idea es seguirla mejorando para que no sea solo un trabajo de la U sino algo que use todos los días.
