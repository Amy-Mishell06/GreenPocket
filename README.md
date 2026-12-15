# 🟢🟡🔴 GreenPocket

> **Control inteligente de gastos personales mediante semáforo dinámico y alertas de compensación de ahorro.**

Aplicación móvil desarrollada en **Flutter y Dart** como proyecto integrador para la asignatura **Desarrollo de Aplicaciones Móviles** (Escuela Politécnica Nacional — Diciembre 2026).

---

## 👥 Integrantes y modalidad

* **Modalidad:** En parejas
* **Integrantes:**
  * **Amy Díaz** 
  * **Carlos Puente**

---

## 🎯 1. Análisis del problema

### Usuarios objetivo
Estudiantes universitarios, jóvenes profesionales y personas con ingresos o presupuestos limitados por ciclo (semanal, quincenal o mensual) que necesitan controlar sus gastos diarios sin perder visibilidad de cuánto pueden gastar hoy sin comprometer el cierre de su período.

### Necesidad identificada
Muchas personas registran sus gastos, pero no saben si el ritmo al que gastan hoy es sostenible para los días que aún restan del mes o quincena. Cuando notan el desbalance, suele ser demasiado tarde para corregir el déficit sin afectar necesidades básicas o metas de ahorro.

### Limitaciones de las soluciones actuales
* **Hojas de cálculo o notas manuales:** Requieren cálculo manual constante y no alertan en tiempo real sobre el impacto de un gasto puntual en los días restantes.
* **Apps tradicionales de finanzas:** Suelen mostrar solo historiales o totales acumulados, sin traducir esos números en una recomendación accionable sobre cuánto ahorrar o ajustar a partir de mañana.

### Propuesta de valor e innovación
**GreenPocket** transforma el registro de cada gasto en una decisión visual inmediata mediante un **semáforo dinámico** y un **motor de compensación**:
1. Evalúa cada gasto frente al margen diario seguro calculado según el presupuesto disponible y los días restantes del ciclo.
2. Clasifica el estado financiero en **Verde**, **Amarillo** o **Rojo**.
3. Si el ritmo entra en alerta o exceso, calcula automáticamente **cuánto debe ahorrar o recortar el usuario en los días siguientes** para recuperar el equilibrio antes de finalizar el ciclo.

---

## 📱 2. Funcionalidades

| Área | Qué hace |
|---|---|
| **Semáforo dinámico** | Calcula la cuota diaria segura (presupuesto − compromisos − meta de ahorro ÷ días) y pinta el día en Verde, Amarillo o Rojo. |
| **Motor de compensación** | Si te pasas, propone cuánto recortar por día con tres modos: Suave, Express o Fin de semana, y muestra cuánto queda para gastar. |
| **Presupuesto por perfil** | Universitario, Profesional o Independiente precargan duración (semana, quincena o mes), montos y compromisos fijos. El presupuesto activo se puede editar sin perder los gastos. |
| **Compromisos fijos** | Suscripciones, pasaje, almuerzo… se apartan al empezar, cada uno con su frecuencia: una vez, diario, lunes a viernes, semanal o X días por semana. |
| **Registro rápido** | Formulario manual, por **voz** (entiende jerga como "dos cincuenta" = $2.50) y por **foto del recibo** (OCR con ML Kit). Registra gastos e ingresos. |
| **Ahorro** | Ahorro Base con lo que sobra cada día (o repartido en los días que quedan) y meta de ahorro con su avance. |
| **Zonas de fuga** | Detecta con GPS los lugares donde sueles romper tu margen y avisa al llegar. |
| **"¿Y si compro?"** | Simula un gasto antes de hacerlo (también al agitar el teléfono). |
| **Reporte semanal** | Barras de gasto por semana, detalle por categoría y el informe del **detective Mochi** con pistas sobre tus gastos. |
| **Mochi** | Mascota animada (Lottie) que reacciona al semáforo y a cada gasto. |
| **Cuenta opcional y respaldo** | Funciona sin internet. Con sesión (correo o Google, vía Supabase) cada cuenta ve solo sus datos y se respaldan en la nube: al cambiar de teléfono se recuperan al iniciar sesión. |
| **Tema claro y oscuro** | Claro, oscuro o según el teléfono; la elección se recuerda. |

---

## 🏗️ 3. Arquitectura y tecnologías

* **Flutter / Dart** con *Clean Architecture* por funcionalidad (`features/*/data · domain · presentation`) y **Provider** para el estado.
* **Drift (SQLite)** es la fuente de verdad local; **Supabase** (Postgres con RLS) es respaldo y autenticación. Ver [`docs/02_ADRs.md`](docs/02_ADRs.md) y [`docs/04_SUPABASE.md`](docs/04_SUPABASE.md).
* **Sistema de diseño Soft Neo-Brutalism** (`lib/core/design_system`): bordes de 2 px, sombras sólidas y paletas clara y oscura.
* Sensores y servicios: `geolocator`, `sensors_plus`, `speech_to_text`, `google_mlkit_text_recognition`, `lottie`.

Documentación: [`docs/`](docs) (visión, ADRs, arquitectura y base de datos, Supabase, perfiles, recibos electrónicos).

---

## ▶️ 4. Cómo ejecutar

```bash
flutter pub get
flutter run            # en un emulador o teléfono con depuración USB
flutter test           # pruebas unitarias y de widgets
flutter build apk --release
```

**Descarga:** el APK listo para instalar está en [Releases](https://github.com/Amy-Mishell06/GreenPocket/releases).

---

## 🤝 5. Aportes de los integrantes

| Integrante | Aporte concreto | Evidencia |
|---|---|---|
| **Amy Díaz** | **Funcionalidad:** motor del semáforo, compensación y Ahorro Base; tablas Drift; registro de gastos con parser de voz y OCR; zonas de fuga; simulador "¿Y si compro?". En la segunda etapa: total por día en el plan de compensación, OCR del total por posición, zonas de fuga por ciclo que caducan, ingresos, destino del sobrante, meta de ahorro y datos separados por cuenta.<br>**Decisiones:** montos en centavos enteros; un ingreso se reparte desde su día hasta el fin del ciclo; el sobrante y la meta se eligen al crear el ciclo; cada fila local guarda su cuenta y los datos de invitado pasan a la cuenta al iniciar sesión. Investigó cómo leer facturas electrónicas del SRI.<br>**Pruebas:** motor y compensación, ingresos, sobrante, meta de ahorro, extractor OCR, zonas de fuga, tipo de movimiento y datos por cuenta. | `lib/features/traffic_engine/domain/`, `lib/features/expenses/`, `lib/core/database/`, `lib/core/session/`, `lib/core/utils/receipt_total_extractor.dart`, `docs/06_RECIBOS_ELECTRONICOS.md`<br>`test/traffic_engine/` (compensation_plan, income, leftover, savings_goal, traffic_engine), `test/expenses/`, `test/core/` (receipt_total_extractor, owner_*, leftover_storage)<br>Commits: `8002fa5`, `457f267`, `35cbb77`, `3aca1bf`, `916f3b3`, `05bf6dd`, `24cc3ec`, `6c46393`, `7448b1f`, `1d3ce7f`, `2885d97`, `843f616` |
| **Carlos Puente** | **Funcionalidad:** documentos de visión, ADRs y arquitectura; esquema de Supabase con RLS; inicio de sesión opcional con correo y Google; Mochi animado con su director de reacciones; perfiles y compromisos fijos; dashboard con pestañas, splash y branding. En la segunda etapa: botones y pestañas sin texto cortado, botón "Iniciar sesión", plan mensual para Independiente, jerga "dos cincuenta" por voz, "presupuesto" en vez de "ciclo", editar el presupuesto activo, frecuencia de compromisos, reporte semanal con el detective Mochi, estadísticas anónimas por zona (Supabase y app, con permiso), tema oscuro y sincronización con Supabase (subida, bajada y last-write-wins).<br>**Decisiones:** Drift como fuente de verdad y Supabase como respaldo con last-write-wins; login opcional; ante un "250" dictado la app pregunta "¿$2.50 o $250?"; estadísticas por zona solo con totales, hash semanal y mínimo 3 personas; gráficos con widgets propios; paleta intercambiable para el tema oscuro.<br>**Pruebas:** Mochi (cara, director, rig), perfiles, compromisos y su frecuencia, edición del presupuesto, parser de voz (jerga), diseño en pantallas de 360 dp, reporte semanal, tema y contraste, sincronización (servidor falso con las reglas de Supabase, más una prueba real con RLS que se deshace), login y splash. Las migraciones de Supabase se aplicaron y revisaron con sus asesores de seguridad. | `docs/01`–`05`, `supabase/migrations/`, `lib/features/auth/`, `lib/features/cycle_plan/`, `lib/features/stats/`, `lib/features/zone_stats/`, `lib/features/traffic_engine/presentation/`, `lib/core/design_system/`, `lib/core/theme/`, `lib/core/network/`<br>`test/traffic_engine/` (mochi_*, user_profile, commitment, commitment_frequency), `test/stats/`, `test/zone_stats/`, `test/core/` (neo_widgets_layout, theme_controller, sync_worker), `test/auth/`, `test/splash/`<br>Commits: `6b4e145`, `0f94cf4`, `72b12af`, `512538f`, `02597b3`, `de38509`, `21eb7f9`, `3760983`, `953947a`, `c9bd1ef`, `0b3df94`, `e31c931`, `0548438`, `2662b29` |
