-- A6: destino de lo que sobra cada día del ciclo.
-- savings  = queda como Ahorro Base (comportamiento de siempre).
-- nextDays = se reparte y sube la cuota de los días que quedan.
-- Los ciclos que ya existían quedan en 'savings' por el valor por defecto.
alter table public.budget_cycles
  add column leftover_mode text not null default 'savings'
    check (leftover_mode in ('savings', 'nextDays'));

comment on column public.budget_cycles.leftover_mode is
  'savings | nextDays. Destino del sobrante de cada día (A6).';