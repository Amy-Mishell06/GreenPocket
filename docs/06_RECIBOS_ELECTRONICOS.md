# 06 · Recibos electrónicos del SRI (A4, investigación)

Estado: investigación. No hay código todavía.

## Qué se quiere

Registrar un gasto a partir de una **factura electrónica del SRI** que llega por correo, sin escribir el monto ni sacarle foto al papel.

## Qué recibe el usuario

Cuando compra con factura electrónica, el negocio le manda un correo con dos archivos:

| Archivo | Qué es | Para GreenPocket |
| --- | --- | --- |
| `.xml` | La factura autorizada por el SRI. Tiene todos los datos en un formato fijo. | Es la fuente exacta: se lee sin OCR y sin errores. |
| `.pdf` (RIDE) | La versión impresa de la factura. Trae un código de barras con la clave de acceso. | Sirve para escanear la clave de acceso. |

### Clave de acceso (49 dígitos)

Es también el número de autorización. Se puede leer sin internet:

| Posición | Largo | Contenido |
| --- | --- | --- |
| 1–8 | 8 | Fecha de emisión (`ddmmaaaa`) |
| 9–10 | 2 | Tipo de comprobante (`01` = factura) |
| 11–23 | 13 | RUC del negocio |
| 24 | 1 | Ambiente (`1` pruebas, `2` producción) |
| 25–30 | 6 | Serie (establecimiento + punto de emisión) |
| 31–39 | 9 | Secuencial |
| 40–47 | 8 | Código numérico |
| 48 | 1 | Tipo de emisión |
| 49 | 1 | Dígito verificador (módulo 11) |

La clave **no trae el monto**. Para el monto hace falta el XML.

### Campos del XML que usaríamos

- `infoTributaria/nombreComercial` o `razonSocial`: descripción del gasto.
- `infoFactura/fechaEmision` (`dd/mm/aaaa`): fecha del gasto.
- `infoFactura/importeTotal`: monto del gasto.
- `infoFactura/propina`: se puede mostrar aparte.
- `infoTributaria/claveAcceso`: para no registrar la misma factura dos veces.

El XML autorizado suele venir envuelto en `<autorizacion>`, con la factura dentro de `<comprobante>` como texto (CDATA). Hay que leer las dos capas.

**Privacidad:** el XML trae el nombre y la cédula del comprador (`identificacionComprador`, `razonSocialComprador`). GreenPocket **no** debe guardarlos.

## Opciones

### A. Compartir el XML a la app (recomendada para empezar)

El usuario abre el correo, toca el `.xml` y lo comparte a GreenPocket, o lo elige desde la app con un selector de archivos. La app lee el XML y llena monto, fecha y descripción.

- Funciona **sin internet** (respeta ADR-001, offline-first).
- Sin errores de lectura: los datos son exactos.
- Paquetes: `xml` para leer y `file_picker` o `receive_sharing_intent` para recibir el archivo.
- En contra: el usuario tiene que dar un paso más en su correo.

### B. Escanear el código de barras del RIDE y consultar al SRI

La app escanea la clave de acceso, con ML Kit Barcode, que ya está en el proyecto por el OCR. Con esa clave consulta el servicio web público del SRI y recibe el XML autorizado.

- Servicio: `https://cel.sri.gob.ec/comprobantes-electronicos-ws/AutorizacionComprobantesOffline?wsdl`, operación `autorizacionComprobante(claveAccesoComprobante)`. Es SOAP.
- En pruebas, el dominio es `celcer.sri.gob.ec`.
- A favor: sirve con el PDF impreso o en pantalla, sin tener el XML.
- En contra: necesita internet y depende de que el servicio del SRI esté arriba. Habría que hacer la consulta en un Edge Function de Supabase o directo desde la app.
- Sin internet, se puede guardar la clave y la fecha (salen de la misma clave) y completar el monto después.

### C. Leer el correo automáticamente (descartada)

Conectar Gmail u Outlook y buscar las facturas solo.

- Pide permisos muy sensibles de lectura de correo. Google exige una revisión de seguridad para esos permisos.
- Es demasiado acceso a datos privados para una app de presupuesto.

### D. OCR del RIDE (ya cubierto)

El OCR de recibos (A3) ya puede leer el total del PDF impreso. Es menos exacto que el XML.

## Recomendación

1. **Fase 1:** opción A. Leer el XML compartido, llenar el formulario de gasto y guardar la clave de acceso.
2. **Fase 2:** opción B, como complemento cuando haya internet.
3. Validar siempre el dígito verificador (módulo 11) antes de aceptar una clave.

## Trabajo estimado (fase 1)

| Paso | Dónde | Tamaño |
| --- | --- | --- |
| `SriInvoiceParser`: XML → monto, fecha, negocio, clave. Con pruebas usando XML de ejemplo. | `lib/core/utils/` | Chico |
| Validador de la clave de acceso (módulo 11) | `lib/core/utils/` | Chico |
| Recibir el archivo (compartir o elegir) | `expenses/data/datasources/` | Mediano |
| Columna `invoiceKey` en `Expenses` para evitar duplicados | Base local (siguiente versión libre) + SQL Supabase | Chico |
| Botón "Factura electrónica" en el formulario de gasto | `add_expense_sheet.dart` | Chico |

## Preguntas para el equipo

- ¿Hacemos la fase 1 en esta entrega o la dejamos documentada?
- ¿La fase 2 llama al SRI desde la app o desde un Edge Function (Carlos)?