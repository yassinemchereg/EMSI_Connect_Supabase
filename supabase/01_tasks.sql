begin;

create table if not exists public.tasks (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  description text,
  completed boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists tasks_user_created_idx
  on public.tasks (user_id, created_at desc);

alter table public.tasks enable row level security;
grant select, insert, update, delete on public.tasks to authenticated;

drop policy if exists "Read own tasks" on public.tasks;
create policy "Read own tasks" on public.tasks
  for select to authenticated using ((select auth.uid()) = user_id);
drop policy if exists "Insert own tasks" on public.tasks;
create policy "Insert own tasks" on public.tasks
  for insert to authenticated with check ((select auth.uid()) = user_id);
drop policy if exists "Update own tasks" on public.tasks;
create policy "Update own tasks" on public.tasks
  for update to authenticated using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
drop policy if exists "Delete own tasks" on public.tasks;
create policy "Delete own tasks" on public.tasks
  for delete to authenticated using ((select auth.uid()) = user_id);

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public' and tablename = 'tasks'
  ) then
    alter publication supabase_realtime add table public.tasks;
  end if;
end;
$$;

commit;
