-- Índice que cubre el FK compuesto expenses(cycle_id, user_id) → budget_cycles(id, user_id).
create index expenses_cycle_user_idx on public.expenses (cycle_id, user_id);
