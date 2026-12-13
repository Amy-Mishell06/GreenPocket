-- =============================================================================
-- GreenPocket — esquema inicial en Supabase (espejo de lib/core/database/tables.dart)
--
-- Reglas (ADR-001):
--  * Drift es la fuente de verdad; Supabase es respaldo y recuperación.
--  * Los UUID los genera el cliente: el upsert por `id` es idempotente.
--  * Nunca se borra una fila sincronizada: se marca `deleted_at` (borrado lógico).
--  * Conflictos: last-write-wins por `updated_at`. Un trigger descarta las
--    actualizaciones más viejas que la fila guardada.
--  * Cada fila pertenece a un usuario (`user_id`) y RLS solo deja ver y
--    modificar las propias.
--  * Orden de subida: budget_cycles → expenses (FK) → leak_zones.
-- =============================================================================

-- Funciones internas fuera del esquema expuesto por la API.
create schema if not exists private;

-- -----------------------------------------------------------------------------
-- Ciclos de presupuesto
-- -----------------------------------------------------------------------------
create table public.budget_cycles (
  id                uuid primary key,
  user_id           uuid not null default auth.uid()
                      references auth.users (id) on delete cascade,
  budget_cents      bigint not null check (budget_cents > 0),
  start_date        date not null,
  end_date          date not null,
  compensation_mode text not null default 'soft'
                      check (compensation_mode in ('soft', 'express', 'weekend')),
  is_active         boolean not null default true,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  deleted_at        timestamptz,
  constraint budget_cycles_dates_chk check (end_date >= start_date),
  constraint budget_cycles_max_length_chk check (end_date - start_date <= 366),
  -- Permite que expenses referencie (id, user_id) y así un gasto nunca
  -- pueda colgarse del ciclo de otra persona.
  constraint budget_cycles_id_user_key unique (id, user_id)
);

comment on table public.budget_cycles is
  'Ciclo de presupuesto (semanal, quincenal, mensual). Montos en centavos.';

create index budget_cycles_user_updated_idx
  on public.budget_cycles (user_id, updated_at);
create index budget_cycles_user_active_idx
  on public.budget_cycles (user_id)
  where is_active and deleted_at is null;

-- -----------------------------------------------------------------------------
-- Gastos
-- -----------------------------------------------------------------------------
create table public.expenses (
  id           uuid primary key,
  user_id      uuid not null default auth.uid()
                 references auth.users (id) on delete cascade,
  cycle_id     uuid not null,
  amount_cents bigint not null check (amount_cents > 0),
  category     text not null
                 check (category in ('food', 'transport', 'leisure', 'study', 'health', 'other')),
  description  text not null default '' check (char_length(description) <= 200),
  source       text not null default 'manual'
                 check (source in ('manual', 'voice', 'ocr')),
  spent_at     timestamptz not null,
  latitude     double precision check (latitude between -90 and 90),
  longitude    double precision check (longitude between -180 and 180),
  broke_margin boolean not null default false,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  constraint expenses_location_pair_chk
    check ((latitude is null) = (longitude is null)),
  constraint expenses_cycle_fk foreign key (cycle_id, user_id)
    references public.budget_cycles (id, user_id) on delete cascade
);

comment on table public.expenses is
  'Gasto registrado (manual, voz u OCR). Montos en centavos.';

create index expenses_user_updated_idx on public.expenses (user_id, updated_at);
create index expenses_cycle_spent_idx  on public.expenses (cycle_id, spent_at desc);

-- -----------------------------------------------------------------------------
-- Zonas de Fuga
-- -----------------------------------------------------------------------------
create table public.leak_zones (
  id            uuid primary key,
  user_id       uuid not null default auth.uid()
                  references auth.users (id) on delete cascade,
  latitude      double precision not null check (latitude between -90 and 90),
  longitude     double precision not null check (longitude between -180 and 180),
  radius_meters double precision not null default 100
                  check (radius_meters > 0 and radius_meters <= 5000),
  hit_count     integer not null default 0 check (hit_count >= 0),
  last_hit_at   timestamptz not null,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  deleted_at    timestamptz
);

comment on table public.leak_zones is
  'Ubicación donde el usuario rompe su margen repetidamente.';

create index leak_zones_user_updated_idx on public.leak_zones (user_id, updated_at);

-- -----------------------------------------------------------------------------
-- Trigger last-write-wins + dueño inmutable
-- -----------------------------------------------------------------------------
create or replace function private.sync_guard()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.user_id is distinct from old.user_id then
    raise exception 'user_id no se puede cambiar' using errcode = '42501';
  end if;
  if new.created_at is distinct from old.created_at then
    new.created_at := old.created_at;
  end if;
  -- Llega un cambio más viejo que el guardado: se ignora en silencio
  -- para que el upsert de un dispositivo desactualizado no pise datos.
  if new.updated_at < old.updated_at then
    return null;
  end if;
  return new;
end;
$$;

create trigger budget_cycles_sync_guard
  before update on public.budget_cycles
  for each row execute function private.sync_guard();

create trigger expenses_sync_guard
  before update on public.expenses
  for each row execute function private.sync_guard();

create trigger leak_zones_sync_guard
  before update on public.leak_zones
  for each row execute function private.sync_guard();

-- -----------------------------------------------------------------------------
-- Row Level Security
-- Sin política DELETE: el borrado es lógico. Al eliminar la cuenta,
-- `on delete cascade` desde auth.users limpia todo.
-- -----------------------------------------------------------------------------
alter table public.budget_cycles enable row level security;
alter table public.expenses      enable row level security;
alter table public.leak_zones    enable row level security;

revoke all on public.budget_cycles, public.expenses, public.leak_zones from anon;
revoke delete, truncate on public.budget_cycles, public.expenses, public.leak_zones
  from authenticated;

-- budget_cycles
create policy "budget_cycles_select_own" on public.budget_cycles
  for select to authenticated
  using ((select auth.uid()) = user_id);
create policy "budget_cycles_insert_own" on public.budget_cycles
  for insert to authenticated
  with check ((select auth.uid()) = user_id);
create policy "budget_cycles_update_own" on public.budget_cycles
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- expenses
create policy "expenses_select_own" on public.expenses
  for select to authenticated
  using ((select auth.uid()) = user_id);
create policy "expenses_insert_own" on public.expenses
  for insert to authenticated
  with check ((select auth.uid()) = user_id);
create policy "expenses_update_own" on public.expenses
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- leak_zones
create policy "leak_zones_select_own" on public.leak_zones
  for select to authenticated
  using ((select auth.uid()) = user_id);
create policy "leak_zones_insert_own" on public.leak_zones
  for insert to authenticated
  with check ((select auth.uid()) = user_id);
create policy "leak_zones_update_own" on public.leak_zones
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
