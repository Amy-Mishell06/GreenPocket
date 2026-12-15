# Architecture Decision Records (ADRs) — GreenPocket

## ADR-001: Persistencia Local Offline-First con Drift (SQLite) y Sincronización con Supabase
- **Estado:** Aceptado
- **Contexto:** Los usuarios registran gastos en movilidad (transporte público, campus, cafeterías) donde la conexión a internet es intermitente, pero requieren respaldo en la nube y recuperación ante cambio de dispositivo.
- **Decisión:** Utilizar **Drift** (SQLite reactivo en Dart) como única fuente de verdad (*Single Source of Truth*) para la UI y el motor matemático, sincronizando de forma asíncrona hacia **Supabase (PostgreSQL)** mediante UUIDs generados en el cliente y banderas de control (`is_synced`, `updated_at`, `deleted_at`).
- **Consecuencias:**
  - *Positivas:* Registro instantáneo sin latencia de red, funcionamiento completo offline y seguridad en la nube mediante Row Level Security (RLS).
  - *Negativas:* Requiere gestionar migraciones locales y resolución básica de conflictos por marca de tiempo (`last-write-wins`).

## ADR-002: Clean Architecture Pragmática (Feature-First) + Provider
- **Estado:** Aceptado
- **Contexto:** El cálculo del semáforo, el colchón verde y las simulaciones *What-if* impactan múltiples componentes visuales simultáneamente y deben ser verificables mediante pruebas unitarias.
- **Decisión:** Estructurar el proyecto por funcionalidades (`traffic_engine`, `expenses`, `auth_sync`) separando estrictamente `domain` (Dart puro), `data` (Drift + Supabase) y `presentation` (Widgets + `ChangeNotifier` con `Selector` granulares).
- **Consecuencias:**
  - *Positivas:* Pruebas unitarias rápidas sobre las fórmulas financieras sin depender del árbol de widgets y trabajo paralelo fluido entre ambos integrantes.
  - *Negativas:* Mayor número de clases de mapeo entre entidades de dominio y modelos de base de datos.

## ADR-003: Extracción Local de Gastos (OCR On-Device y Parser RegEx)
- **Estado:** Aceptado
- **Contexto:** Registrar un gasto debe tomar menos de 3 segundos sin depender de APIs externas de pago ni conexión a internet.
- **Decisión:** Implementar `google_mlkit_text_recognition` para lectura de recibos físicos junto con un parser léxico basado en expresiones regulares en Dart para frases cortas.
- **Consecuencias:**
  - *Positivas:* Cero costos de infraestructura, privacidad de datos financieros y disponibilidad offline.
  - *Negativas:* Requiere pantalla de confirmación rápida antes de persistir para corregir posibles errores de lectura óptica.

## ADR-004: Animaciones Reactivas Dirigidas por Estado (Rive / Lottie)
- **Estado:** Aceptado
- **Contexto:** El semáforo traslúcido y el escudo del Colchón Verde deben comunicar cambios de estado sin saturar la pantalla con texto.
- **Decisión:** Controlar las animaciones mediante máquinas de estado (`StateMachineController` en Rive) o segmentos de fotogramas (`AnimationController` en Lottie) vinculados directamente al `TrafficEngineProvider`.
- **Consecuencias:**
  - *Positivas:* Retroalimentación visual inmediata durante simulaciones *What-if* y bajo consumo de recursos al evitar bucles innecesarios.
  - *Negativas:* Exige mantener sincronizados los nombres de inputs/frames entre el archivo vectorial y el código Dart.
- **Implementación:** Mochi usa Lottie (`assets/animations/mochi_peek.json`) con segmentos por marcador. Qué reacción toca en cada momento lo decide `MochiDirector` (Dart puro, `traffic_engine/presentation/mochi/`): prioridades (el susto le gana a la moneda), cola corta con caducidad y reglas anti-repetición, cubiertas por tests unitarios. `test/traffic_engine/mochi_rig_test.dart` vigila que los nombres de capas y marcadores del JSON coincidan con el código.

## ADR-005: Login Diferido (Lazy Login)
- **Estado:** Aceptado
- **Contexto:** Pedir una cuenta antes de mostrar el valor de la app aumenta el abandono en el primer uso, y GreenPocket ya guarda todo localmente (ADR-001).
- **Decisión:** La cuenta de Supabase es opcional. La app abre directo en la configuración del ciclo o el Dashboard; el inicio de sesión (correo o Google) se ofrece desde el menú de cuenta para respaldar los datos en la nube y se cierra solo al completar la sesión.
- **Consecuencias:**
  - *Positivas:* Primer uso sin fricción y funcionamiento completo sin internet ni cuenta.
  - *Negativas:* Al iniciar sesión por primera vez, la sincronización debe subir los datos creados sin cuenta y asignarlos al nuevo usuario (`user_id` por defecto en Supabase).
