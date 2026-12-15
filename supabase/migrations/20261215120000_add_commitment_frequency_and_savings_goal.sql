-- C9: cada compromiso fijo tiene una frecuencia (el pasaje no se paga todos
-- los días). is_daily se mantiene para filas y versiones viejas de la app.
alter table public.cycle_commitments
  add column frequency text not null default 'once'
    check (frequency in ('once', 'daily', 'weekdays', 'weekly', 'perWeek')),
  add column times_per_week smallint not null default 3
    check (times_per_week between 1 and 7);

update public.cycle_commitments set frequency = 'daily' where is_daily;

comment on column public.cycle_commitments.frequency is
  'once | daily | weekdays | weekly | perWeek. Cada cuánto se paga (C9).';
comment on column public.cycle_commitments.times_per_week is
  'Días por semana cuando frequency = perWeek (C9).';

-- A7: meta de ahorro apartada al inicio del ciclo.
alter table public.budget_cycles
  add column savings_goal_cents bigint not null default 0
    check (savings_goal_cents >= 0);

comment on column public.budget_cycles.savings_goal_cents is
  'Meta de ahorro apartada al inicio, en centavos (A7).';
