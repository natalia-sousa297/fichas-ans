-- Fichas ANS: aba Financeiro (rodar depois de cpf-vencimento.sql)
-- Controle de entradas e saídas só da administração do sistema (contas com is_admin).
-- As lojas que compraram o sistema não veem nem gravam nada aqui: a trava está nas regras abaixo.
create table if not exists public.financeiro (
  id uuid primary key default gen_random_uuid(),
  owner uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  tipo text not null check (tipo in ('entrada', 'saida')),
  valor integer not null check (valor > 0),          -- em centavos
  data date not null default current_date,
  categoria text not null default '',
  conta text not null default '',
  descricao text not null default '',
  criado_em timestamptz not null default now()
);
create index if not exists financeiro_owner_data_idx on public.financeiro(owner, data);

alter table public.financeiro enable row level security;
revoke all on public.financeiro from anon;
grant select, insert, update, delete on public.financeiro to authenticated;

drop policy if exists "financeiro: só administração" on public.financeiro;
create policy "financeiro: só administração" on public.financeiro
  for all to authenticated
  using (owner = (select auth.uid()) and (select private.is_admin()) and (select private.is_active()))
  with check (owner = (select auth.uid()) and (select private.is_admin()) and (select private.is_active()));
