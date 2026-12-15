-- Compromisos fijos por ciclo (suscripciones, pasaje…). Ver docs/05_PERFILES.md.
alter table public.budget_cycles
  add column reserved_cents bigint not null default 0
    check (reserved_cents >= 0);

comment on column public.budget_cycles.reserved_cents is
  'Total apartado para compromisos fijos al iniciar el ciclo, en centavos.';

create table public.cycle_commitments (
  id           uuid primary key,
  user_id      uuid not null default auth.uid()
                 references auth.users (id) on delete cascade,
  cycle_id     uuid not null,
  title        text not null check (char_length(title) between 1 and 60),
  amount_cents bigint not null check (amount_cents > 0),
  is_daily     boolean not null default false,
  icon_key     text check (char_length(icon_key) <= 40),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  deleted_at   timestamptz,
  constraint cycle_commitments_cycle_fk foreign key (cycle_id, user_id)
    references public.budget_cycles (id, user_id) on delete cascade
);

comment on table public.cycle_commitments is
  'Compromiso fijo apartado al iniciar un ciclo. Monto por ciclo o por día (is_daily), en centavos.';

create index cycle_commitments_user_updated_idx
  on public.cycle_commitments (user_id, updated_at);
create index cycle_commitments_cycle_user_idx
  on public.cycle_commitments (cycle_id, user_id);

create trigger cycle_commitments_sync_guard
  before update on public.cycle_commitments
  for each row execute function private.sync_guard();

alter table public.cycle_commitments enable row level security;
revoke all on public.cycle_commitments from anon;
revoke delete, truncate on public.cycle_commitments from authenticated;

create policy "cycle_commitments_select_own" on public.cycle_commitments
  for select to authenticated
  using ((select auth.uid()) = user_id);
create policy "cycle_commitments_insert_own" on public.cycle_commitments
  for insert to authenticated
  with check ((select auth.uid()) = user_id);
create policy "cycle_commitments_update_own" on public.cycle_commitments
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
