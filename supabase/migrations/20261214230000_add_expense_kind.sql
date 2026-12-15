-- A5: registrar ingresos además de gastos.
-- Un ingreso suma al dinero disponible del ciclo; los movimientos que ya
-- existían quedan como gastos gracias al valor por defecto.
alter table public.expenses
  add column kind text not null default 'expense'
    check (kind in ('expense', 'income'));

comment on column public.expenses.kind is
  'expense | income. Un ingreso suma al dinero disponible del ciclo (A5).';