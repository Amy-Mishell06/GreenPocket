-- =============================================================================
-- C13: estadísticas anónimas de gasto por zona (lado de Supabase de A9).
--
-- La app (A9) agrupa los gastos por zona aproximada y semana, pide
-- consentimiento y envía SOLO totales con submit_zone_totals(). Aquí:
--  * No se guarda user_id. Cada reporte lleva un hash del usuario con una sal
--    secreta y la semana: sirve para contar personas distintas, pero no
--    permite unir los reportes de semanas diferentes ni saber quién es.
--  * Nadie lee la tabla directamente (RLS sin políticas y sin permisos).
--  * zone_stats() solo muestra una zona si la reportaron 3 personas o más.
-- =============================================================================

-- Sal secreta para el hash. Solo la leen las funciones de abajo.
create table private.app_secrets (
  key   text primary key,
  value text not null
);
alter table private.app_secrets enable row level security;
revoke all on private.app_secrets from public, anon, authenticated;

insert into private.app_secrets (key, value)
values ('zone_salt', replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''));

create table public.zone_spending_reports (
  id             uuid primary key default gen_random_uuid(),
  reporter_hash  text not null,
  -- Centro de la zona redondeado a 2 decimales (~1,1 km).
  zone_lat       numeric(5, 2) not null check (zone_lat between -90 and 90),
  zone_lng       numeric(5, 2) not null check (zone_lng between -180 and 180),
  -- Lunes de la semana reportada.
  week_start     date not null check (extract(isodow from week_start) = 1),
  category       text not null
                   check (category in ('food', 'transport', 'leisure', 'study', 'health', 'other')),
  amount_cents   bigint not null check (amount_cents > 0 and amount_cents <= 100000000),
  expense_count  integer not null check (expense_count between 1 and 10000),
  updated_at     timestamptz not null default now(),
  -- Reenviar la misma semana reemplaza el total en vez de sumarlo dos veces.
  constraint zone_spending_reports_one_per_reporter
    unique (reporter_hash, zone_lat, zone_lng, week_start, category)
);

comment on table public.zone_spending_reports is
  'Totales anónimos de gasto por zona (~1 km), semana y categoría (C13/A9). Sin user_id.';

create index zone_spending_reports_zone_week_idx
  on public.zone_spending_reports (zone_lat, zone_lng, week_start);

alter table public.zone_spending_reports enable row level security;
revoke all on public.zone_spending_reports from anon, authenticated;

-- -----------------------------------------------------------------------------
-- Envío desde la app (A9). reports es un arreglo JSON:
--   [{"zone_lat": -0.18, "zone_lng": -78.48, "week_start": "2026-12-14",
--     "category": "food", "amount_cents": 1250, "expense_count": 3}, ...]
-- Devuelve cuántas filas se guardaron.
-- -----------------------------------------------------------------------------
create or replace function public.submit_zone_totals(reports jsonb)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid   uuid := auth.uid();
  salt  text;
  item  jsonb;
  week  date;
  saved integer := 0;
begin
  if uid is null then
    raise exception 'Se necesita iniciar sesión' using errcode = '42501';
  end if;
  if jsonb_typeof(reports) <> 'array' or jsonb_array_length(reports) > 200 then
    raise exception 'reports debe ser un arreglo de hasta 200 filas' using errcode = '22023';
  end if;

  select value into salt from private.app_secrets where key = 'zone_salt';

  for item in select * from jsonb_array_elements(reports) loop
    week := (item ->> 'week_start')::date;
    -- Solo semanas recientes: nada del futuro ni de hace más de 8 semanas.
    if week > current_date or week < current_date - 56 then
      continue;
    end if;
    insert into public.zone_spending_reports as r
      (reporter_hash, zone_lat, zone_lng, week_start, category, amount_cents, expense_count)
    values (
      encode(sha256(convert_to(uid::text || ':' || week::text || ':' || salt, 'UTF8')), 'hex'),
      round((item ->> 'zone_lat')::numeric, 2),
      round((item ->> 'zone_lng')::numeric, 2),
      week,
      item ->> 'category',
      (item ->> 'amount_cents')::bigint,
      (item ->> 'expense_count')::integer
    )
    on conflict on constraint zone_spending_reports_one_per_reporter do update
      set amount_cents  = excluded.amount_cents,
          expense_count = excluded.expense_count,
          updated_at    = now();
    saved := saved + 1;
  end loop;
  return saved;
end;
$$;

revoke all on function public.submit_zone_totals(jsonb) from public, anon;
grant execute on function public.submit_zone_totals(jsonb) to authenticated;

-- -----------------------------------------------------------------------------
-- Lectura: gasto por zona y categoría en un rectángulo, de las últimas
-- [weeks] semanas. Solo zonas con 3 personas distintas o más.
-- -----------------------------------------------------------------------------
create or replace function public.zone_stats(
  min_lat double precision,
  min_lng double precision,
  max_lat double precision,
  max_lng double precision,
  weeks   integer default 4
)
returns table (
  zone_lat        numeric,
  zone_lng        numeric,
  category        text,
  people          bigint,
  total_cents     bigint,
  avg_cents_per_person bigint
)
language sql
stable
security definer
set search_path = ''
as $$
  select r.zone_lat,
         r.zone_lng,
         r.category,
         count(distinct r.reporter_hash)                             as people,
         sum(r.amount_cents)::bigint                                 as total_cents,
         (sum(r.amount_cents) / count(distinct r.reporter_hash))::bigint as avg_cents_per_person
  from public.zone_spending_reports r
  where r.zone_lat between min_lat and max_lat
    and r.zone_lng between min_lng and max_lng
    and r.week_start >= current_date - 7 * least(greatest(weeks, 1), 8)
  group by r.zone_lat, r.zone_lng, r.category
  having count(distinct r.reporter_hash) >= 3
  order by total_cents desc
  limit 500;
$$;

revoke all on function public.zone_stats(double precision, double precision, double precision, double precision, integer) from public, anon;
grant execute on function public.zone_stats(double precision, double precision, double precision, double precision, integer) to authenticated;
