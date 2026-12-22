-- Fichas ANS: "Meu salário" dentro do Financeiro (rodar depois de contas-e-avisos.sql)
-- Guarda o plano de divisão do dinheiro da administração: salário fixo e quanto separar para mercadoria e reserva.
-- Só a conta de administração lê e grava (as lojas que compraram o sistema não têm acesso).
create table if not exists public.fin_plano (
  id uuid primary key,                                 -- o app usa o mesmo id da conta
  owner uuid not null unique default auth.uid() references public.profiles(id) on delete cascade,
  salario integer not null default 0 check (salario >= 0),          -- em centavos, por mês
  merc smallint not null default 50 check (merc between 0 and 100),   -- % do recebido para repor mercadoria
  reserva smallint not null default 10 check (reserva between 0 and 100), -- % do recebido guardado para atrasos
  atualizado_em timestamptz not null default now(),
  check (merc + reserva <= 100)
);

alter table public.fin_plano enable row level security;
revoke all on public.fin_plano from anon;
grant select, insert, update, delete on public.fin_plano to authenticated;

drop policy if exists "fin_plano: só administração" on public.fin_plano;
create policy "fin_plano: só administração" on public.fin_plano
  for all to authenticated
  using (owner = (select auth.uid()) and (select private.is_admin()) and (select private.is_active()))
  with check (owner = (select auth.uid()) and (select private.is_admin()) and (select private.is_active()));

-- Data a partir da qual os recebimentos das fichas entram sozinhos no financeiro.
-- Antes dela, as entradas foram trazidas de outro app (assim nada é contado duas vezes).
alter table public.fin_plano add column if not exists fichas_desde date;

-- Desde dez/2026 o app usa a coluna "salario" como a PORCENTAGEM do salário (0 = padrão de 30%).
-- O lucro da empresa é o que sobra: 100 - salario - merc - reserva. A conta é feita por semana.
