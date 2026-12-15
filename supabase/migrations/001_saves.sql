-- GymDream · partidas y perfiles en la nube.
-- Requiere Clerk como proveedor en Authentication > Third-party auth: el
-- token de sesión de Clerk trae el id del usuario en "sub" y el rol
-- "authenticated". Cada persona solo ve y cambia sus propias filas.

create table if not exists public.saves (
  user_id text primary key default (auth.jwt() ->> 'sub'),
  data jsonb not null,
  version integer not null default 0,
  updated_at timestamptz not null default now(),
  constraint saves_data_is_object check (jsonb_typeof(data) = 'object'),
  -- Una partida pesa unos pocos KB; el límite frena abusos.
  constraint saves_data_size check (pg_column_size(data) < 1048576)
);

alter table public.saves enable row level security;

drop policy if exists "saves: leer la propia" on public.saves;
create policy "saves: leer la propia" on public.saves
  for select to authenticated
  using ((select auth.jwt() ->> 'sub') = user_id);

drop policy if exists "saves: crear la propia" on public.saves;
create policy "saves: crear la propia" on public.saves
  for insert to authenticated
  with check ((select auth.jwt() ->> 'sub') = user_id);

drop policy if exists "saves: actualizar la propia" on public.saves;
create policy "saves: actualizar la propia" on public.saves
  for update to authenticated
  using ((select auth.jwt() ->> 'sub') = user_id)
  with check ((select auth.jwt() ->> 'sub') = user_id);

create table if not exists public.profiles (
  user_id text primary key default (auth.jwt() ->> 'sub'),
  display_name text check (char_length(display_name) <= 40),
  gym_name text check (char_length(gym_name) <= 40),
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

drop policy if exists "profiles: leer el propio" on public.profiles;
create policy "profiles: leer el propio" on public.profiles
  for select to authenticated
  using ((select auth.jwt() ->> 'sub') = user_id);

drop policy if exists "profiles: crear el propio" on public.profiles;
create policy "profiles: crear el propio" on public.profiles
  for insert to authenticated
  with check ((select auth.jwt() ->> 'sub') = user_id);

drop policy if exists "profiles: actualizar el propio" on public.profiles;
create policy "profiles: actualizar el propio" on public.profiles
  for update to authenticated
  using ((select auth.jwt() ->> 'sub') = user_id)
  with check ((select auth.jwt() ->> 'sub') = user_id);

-- Sin sesión no se puede leer ni escribir nada; tampoco borrar con sesión.
revoke all on public.saves, public.profiles from anon;
revoke delete on public.saves, public.profiles from authenticated;
grant select, insert, update on public.saves, public.profiles to authenticated;
