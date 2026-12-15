# Supabase — Esquema remoto y contrato de sincronización

**Proyecto:** `GreenPocket` (ref `xackpjftotbcfzswdnof`, región us-east-2)
**Migraciones:** [`supabase/migrations/`](../supabase/migrations/) (aplicadas en el proyecto remoto)

Supabase es el **respaldo en la nube**; la fuente de verdad sigue siendo Drift (ADR-001).
La app funciona 100 % offline sin Supabase: las filas quedan con `is_synced = false`
hasta que exista el `SyncWorker`.

## 1. Tablas

Espejo de [`lib/core/database/tables.dart`](../lib/core/database/tables.dart) en `snake_case`.
`is_synced` **no** existe en el servidor: es una bandera solo local.

| Tabla | Columnas clave | Reglas (CHECK) |
|---|---|---|
| `budget_cycles` | `id uuid`, `user_id`, `budget_cents bigint`, `start_date date`, `end_date date`, `compensation_mode`, `profile`, `reserved_cents`, `is_active` | `budget_cents > 0` · `end_date >= start_date` · ciclo ≤ 367 días · modo ∈ `soft/express/weekend` · perfil ∈ `student/professional/freelance` o null |
| `expenses` | `id uuid`, `user_id`, `cycle_id`, `amount_cents bigint`, `category`, `description`, `source`, `spent_at timestamptz`, `latitude`, `longitude`, `broke_margin` | `amount_cents > 0` · categoría ∈ `ExpenseCategory` · fuente ∈ `manual/voice/ocr` · descripción ≤ 200 · lat/long en rango y ambas o ninguna |
| `cycle_commitments` | `id uuid`, `user_id`, `cycle_id`, `title`, `amount_cents bigint`, `is_daily`, `icon_key` | `amount_cents > 0` · título 1–60 · FK `(cycle_id, user_id)` al ciclo del mismo usuario |
| `leak_zones` | `id uuid`, `user_id`, `latitude`, `longitude`, `radius_meters`, `hit_count`, `last_hit_at` | radio entre 0 y 5000 m · `hit_count >= 0` |

Todas tienen `created_at`, `updated_at` y `deleted_at` (`timestamptz`).

- `user_id` toma `auth.uid()` por defecto: el cliente **no** necesita enviarlo.
- `expenses (cycle_id, user_id)` referencia `budget_cycles (id, user_id)`: un gasto
  nunca puede colgarse del ciclo de otra persona.
- Montos siempre en **centavos** (igual que en Drift).

## 2. Seguridad (RLS)

- RLS activo en las tres tablas. Políticas `select / insert / update` solo para el rol
  `authenticated` y solo sobre filas con `user_id = auth.uid()`.
- **Sin DELETE**: el borrado es lógico (`deleted_at`). Al eliminar la cuenta en
  `auth.users`, `on delete cascade` borra todos sus datos.
- El rol `anon` no tiene ningún permiso sobre estas tablas.
- Verificado con dos usuarios simulados: B no ve ni modifica datos de A, no puede
  insertar a nombre de A ni colgar gastos de ciclos de A; `anon` no puede leer.

## 3. Conflictos: last-write-wins

El trigger `private.sync_guard()` (BEFORE UPDATE en las tres tablas):

1. Impide cambiar `user_id` y conserva el `created_at` original.
2. Si el `updated_at` entrante es **más viejo** que el guardado, descarta el
   cambio sin error. Así un dispositivo desactualizado puede hacer upsert sin
   pisar datos más nuevos.

Por eso el cliente **siempre** debe actualizar `updated_at` al modificar una fila
(los DAOs ya lo hacen).

## 4. Contrato del SyncWorker (pendiente en la app)

**Subida (push)**, en este orden por las llaves foráneas:

1. `budget_cycles` → 2. `cycle_commitments` → 3. `expenses` → 4. `leak_zones`

```dart
await supabase.from('budget_cycles').upsert(rows, onConflict: 'id');
await cyclesDao.markSynced(ids);
```

Fechas: `start_date` / `end_date` se envían como `yyyy-MM-dd`; los demás
`DateTime` como ISO-8601 en UTC (`toUtc().toIso8601String()`).

**Bajada (pull)**, por tabla, guardando la última marca recibida:

```dart
supabase.from('expenses').select().gt('updated_at', lastPulledAt.toIso8601String());
```

Al aplicar filas remotas en Drift, gana la de `updated_at` más reciente y se
guarda con `is_synced = true`.

**Sesión:** las políticas exigen un usuario autenticado (ver sección 5).

## 5. Autenticación

Feature [`lib/features/auth/`](../lib/features/auth/): correo + contraseña y Google.

**Login diferido (ADR-005):** la cuenta es opcional. La app abre directo y funciona sin
sesión; el login se ofrece desde el menú de cuenta del Dashboard (ícono de nube tachada)
para respaldar los datos. La sesión se guarda en el teléfono, así que tras el primer
login la app sigue abriendo sin internet.

| Pieza | Valor |
|---|---|
| Deep link | `greenpocket://login-callback` ([`SupabaseConfig.authRedirect`](../lib/core/network/supabase_config.dart)) |
| Android | `intent-filter` en `AndroidManifest.xml` (scheme `greenpocket`, host `login-callback`) |
| iOS | `CFBundleURLTypes` en `ios/Runner/Info.plist` |
| Correo | SMTP propio (Brevo). Confirmación obligatoria (`mailer_autoconfirm = false`) |
| Google | OAuth en navegador externo → callback de Supabase → deep link |

**Configuración en el panel de Supabase (obligatoria):**

1. *Authentication → URL Configuration → Redirect URLs*: agregar
   `greenpocket://login-callback`. Si falta, Supabase usa la *Site URL*
   (`http://localhost:3000`) y el enlace no abre la app.
2. *Authentication → Email Templates → Confirm signup*: pegar
   [`supabase/templates/confirm_signup.html`](../supabase/templates/confirm_signup.html)
   (usa `{{ .ConfirmationURL }}`).
3. *Google Cloud Console → Credentials → OAuth client (Web)*: el *Authorized redirect URI*
   debe ser `https://xackpjftotbcfzswdnof.supabase.co/auth/v1/callback`.

**Verificación:** registrarse en la app → el correo llega con el remitente de Brevo
(*Transactional → Logs* = *Delivered*) → al tocar "Activar mi cuenta" en el celular se
abre GreenPocket con la sesión iniciada.

## 6. Estadísticas anónimas por zona (C13 / A9)

Migración: `supabase/migrations/20261215130000_zone_spending_stats.sql`.

La tabla `zone_spending_reports` guarda **solo totales**, sin `user_id`. Nadie la lee
ni escribe directamente (RLS sin políticas y sin permisos). Se usa a través de dos
funciones RPC, solo con sesión iniciada:

**Enviar** (lado de la app, A9) — después de pedir consentimiento:

```dart
await supabase.rpc('submit_zone_totals', params: {
  'reports': [
    {
      'zone_lat': -0.18,          // latitud redondeada a 2 decimales (~1,1 km)
      'zone_lng': -78.48,
      'week_start': '2026-12-14', // lunes de la semana
      'category': 'food',         // clave de ExpenseCategory
      'amount_cents': 1250,       // total de gastos (no ingresos) de esa semana
      'expense_count': 3,
    },
  ],
});
```

- Hasta 200 filas por llamada; semanas de las últimas 8, nunca futuras.
- Reenviar la misma zona, semana y categoría **reemplaza** el total (no lo suma).
- El servidor guarda un hash del usuario con una sal secreta y la semana: sirve
  para contar personas distintas, pero no se puede saber quién es ni unir semanas.

**Leer:**

```dart
final rows = await supabase.rpc('zone_stats', params: {
  'min_lat': -0.30, 'min_lng': -78.60, 'max_lat': -0.05, 'max_lng': -78.40,
  'weeks': 4, // 1 a 8
});
// zone_lat, zone_lng, category, people, total_cents, avg_cents_per_person
```

Una zona solo aparece si la reportaron **3 personas o más**.

**Lado de la app** (`lib/features/zone_stats/`): `BuildZoneTotals` agrupa los gastos con
ubicación (sin ingresos) de las últimas 8 semanas; `ZoneShareProvider` envía solo si la
persona aceptó en la tarjeta "Gasto por zona, anónimo" de la pestaña Reporte y tiene
sesión, como mucho una vez al día (al abrir o volver a la app).
