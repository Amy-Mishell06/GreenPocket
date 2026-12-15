-- Perfil del usuario elegido al crear el ciclo (ver UserProfile en la app).
-- Nullable: los ciclos creados antes de los perfiles no tienen uno.
alter table public.budget_cycles
  add column profile text
    check (profile in ('student', 'professional', 'freelance'));

comment on column public.budget_cycles.profile is
  'student | professional | freelance. Personaliza los valores sugeridos del ciclo.';
