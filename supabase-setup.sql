-- ============================================================
-- ROTA EXPRESS — Setup Supabase
-- Rode este SQL no SQL Editor do seu projeto Supabase
-- ============================================================

-- 1) Tabela de administradores (login por CPF ou celular)
create table if not exists public.admin_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null unique,
  name text not null default 'Administrador',
  cpf text unique,          -- só dígitos, ex: '12345678909'
  phone text unique,        -- só dígitos com DDD, ex: '82999999999'
  role text not null default 'admin',
  created_at timestamptz not null default now()
);

-- 2) Tabela de rotas
create table if not exists public.routes (
  id text primary key,
  name text not null,
  client text not null,
  date date,
  start_time time,
  status text not null default 'ativa', -- ativa | concluida | cancelada
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 3) Tabela de pedidos
create table if not exists public.orders (
  id bigint primary key,
  route_id text not null references public.routes(id) on delete cascade,
  name text not null,
  phone text,
  address text not null,
  fee numeric not null default 0,
  status text not null default 'pendente', -- pendente | em_rota | entregue | nao_localizado
  note text,
  created_at timestamptz not null default now()
);

-- 4) Índices úteis
create index if not exists idx_admin_cpf on public.admin_profiles(cpf);
create index if not exists idx_admin_phone on public.admin_profiles(phone);
create index if not exists idx_orders_route on public.orders(route_id);

-- 5) Ativar RLS
alter table public.admin_profiles enable row level security;
alter table public.routes enable row level security;
alter table public.orders enable row level security;

-- 6) Políticas RLS
-- admin_profiles: cada administrador autenticado só pode ler o próprio perfil.
-- O login por CPF/celular usa a função lookup_admin_login abaixo, não SELECT público.
drop policy if exists "admin_profiles_select" on public.admin_profiles;
drop policy if exists "admin_profiles_select_own" on public.admin_profiles;
create policy "admin_profiles_select_own" on public.admin_profiles
  for select to authenticated using (auth.uid() = id);

-- routes: leitura pública (para página #acompanhar) + escrita só autenticada
drop policy if exists "routes_select_public" on public.routes;
create policy "routes_select_public" on public.routes
  for select using (true);

drop policy if exists "routes_write_auth" on public.routes;
create policy "routes_write_auth" on public.routes
  for all using (auth.role() = 'authenticated') with check (auth.role() = 'authenticated');

-- orders: leitura pública + escrita só autenticada
drop policy if exists "orders_select_public" on public.orders;
create policy "orders_select_public" on public.orders
  for select using (true);

drop policy if exists "orders_write_auth" on public.orders;
create policy "orders_write_auth" on public.orders
  for all using (auth.role() = 'authenticated') with check (auth.role() = 'authenticated');

-- ============================================================
-- COMO CRIAR O ADMINISTRADOR:
-- 1) No painel Supabase: Authentication > Users > Add user
--    - Email: ex. admin@rotaexpress.local (pode ser fictício)
--    - Password: a senha do admin
--    - Marque "Auto Confirm User"
-- 2) Copie o UUID do usuário criado
-- 3) Rode o INSERT abaixo (troque os valores):
-- ============================================================
-- insert into public.admin_profiles (id, email, name, cpf, phone)
-- values (
--   'UUID-DO-USUARIO-AQUI',
--   'admin@rotaexpress.local',
--   'Administrador',
--   '12345678909',   -- CPF só dígitos
--   '82999999999'    -- Celular só dígitos com DDD
-- );

-- ============================================================
-- 7) TEMPO REAL — habilitar publicação para Realtime
-- Necessário para a página #acompanhar atualizar sozinha
-- quando o entregador muda o status do pedido.
-- ============================================================
-- Remove e re-adiciona as tabelas à publicação (idempotente)
do $$
begin
  -- routes
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'routes'
  ) then
    alter publication supabase_realtime add table public.routes;
  end if;

  -- orders
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'orders'
  ) then
    alter publication supabase_realtime add table public.orders;
  end if;
end $$;

-- Alternativa manual (se o bloco acima falhar):
-- alter publication supabase_realtime add table public.routes, public.orders;

-- ============================================================
-- 8) Login seguro por CPF/celular
-- Não concedemos SELECT público em admin_profiles. O cliente recebe
-- somente o e-mail correspondente ao identificador informado.
-- ============================================================
create or replace function public.lookup_admin_login(p_identifier text)
returns table(email text, name text)
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select ap.email, ap.name
  from public.admin_profiles ap
  where ap.cpf = regexp_replace(coalesce(p_identifier, ''), '[^0-9]', '', 'g')
     or ap.phone = regexp_replace(coalesce(p_identifier, ''), '[^0-9]', '', 'g')
  limit 1;
$$;

revoke all on function public.lookup_admin_login(text) from public;
grant execute on function public.lookup_admin_login(text) to anon, authenticated;

-- Permissões explícitas para os papéis usados pelo app.
grant select on public.admin_profiles to authenticated;
grant select on public.routes, public.orders to anon, authenticated;
grant insert, update, delete on public.routes, public.orders to authenticated;
