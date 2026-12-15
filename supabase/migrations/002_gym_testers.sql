-- Alta exclusivamente administrativa. Una cuenta nueva nunca hereda el acceso.
begin;
create table if not exists public.gym_testers (
  user_id text primary key,
  enabled boolean not null default true
);
alter table public.gym_testers enable row level security;
revoke all on public.gym_testers from public, anon, authenticated;
grant select (user_id, enabled) on public.gym_testers to authenticated;
drop policy if exists gym_tester_self on public.gym_testers;
create policy gym_tester_self on public.gym_testers for select to authenticated
  using (enabled and user_id = (select auth.jwt()->>'sub'));
notify pgrst, 'reload schema';
commit;
