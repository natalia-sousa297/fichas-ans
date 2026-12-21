-- Fichas ANS: contas a pagar (Financeiro) e aviso diário no celular (rodar depois de financeiro.sql)

-- ---------- contas a pagar: só a administração, como o Financeiro ----------
create table if not exists public.contas_pagar (
  id uuid primary key default gen_random_uuid(),
  owner uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  descricao text not null,
  valor integer not null check (valor > 0),           -- em centavos
  vencimento date not null,
  categoria text not null default '',
  conta text not null default '',
  mensal boolean not null default false,             -- repete todo mês
  dia smallint check (dia is null or dia between 1 and 31), -- dia do mês das contas mensais
  pago_em date,
  fin_id uuid,                                        -- lançamento de saída criado ao pagar
  criado_em timestamptz not null default now()
);
create index if not exists contas_pagar_owner_venc_idx on public.contas_pagar(owner, vencimento);
alter table public.contas_pagar enable row level security;
revoke all on public.contas_pagar from anon;
grant select, insert, update, delete on public.contas_pagar to authenticated;
drop policy if exists "contas a pagar: só administração" on public.contas_pagar;
create policy "contas a pagar: só administração" on public.contas_pagar
  for all to authenticated
  using (owner = (select auth.uid()) and (select private.is_admin()) and (select private.is_active()))
  with check (owner = (select auth.uid()) and (select private.is_admin()) and (select private.is_active()));

-- ---------- aviso diário: celulares inscritos ----------
create table if not exists public.push_inscricoes (
  endpoint text primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  p256dh text not null,
  auth text not null,
  hora smallint not null default 7 check (hora between 0 and 23), -- hora de Brasília
  criado_em timestamptz not null default now()
);
create index if not exists push_inscricoes_user_idx on public.push_inscricoes(user_id);
alter table public.push_inscricoes enable row level security;
revoke all on public.push_inscricoes from anon, authenticated;
grant select, delete on public.push_inscricoes to authenticated;
drop policy if exists "avisos: ver os próprios" on public.push_inscricoes;
create policy "avisos: ver os próprios" on public.push_inscricoes for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists "avisos: apagar os próprios" on public.push_inscricoes;
create policy "avisos: apagar os próprios" on public.push_inscricoes for delete to authenticated using (user_id = (select auth.uid()));

-- inscreve este celular para a conta que está usando (se outra conta usava o mesmo celular, passa para esta)
create or replace function public.push_inscrever(p_endpoint text, p_p256dh text, p_auth text, p_hora smallint)
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or not private.is_active() then raise exception 'Conta sem acesso'; end if;
  if p_endpoint !~ '^https://' or length(p_endpoint) > 1000 then raise exception 'Inscrição inválida'; end if;
  insert into public.push_inscricoes (endpoint, user_id, p256dh, auth, hora)
  values (p_endpoint, auth.uid(), p_p256dh, p_auth, greatest(0, least(23, coalesce(p_hora, 7))))
  on conflict (endpoint) do update set user_id = excluded.user_id, p256dh = excluded.p256dh, auth = excluded.auth, hora = excluded.hora;
end $$;
revoke execute on function public.push_inscrever(text, text, text, smallint) from public, anon;
grant execute on function public.push_inscrever(text, text, text, smallint) to authenticated;

-- chaves do envio (VAPID) e segredo do agendamento: só o servidor lê (sem regras = ninguém da API acessa)
create table if not exists public.push_config (chave text primary key, valor text not null);
alter table public.push_config enable row level security;
revoke all on public.push_config from anon, authenticated;
-- preencher uma vez (não guardar a chave privada no repositório):
-- insert into public.push_config values ('vapid_publica', '...'), ('vapid_privada', '...'), ('segredo', '...');

-- ---------- agendamento: chama a função "aviso-diario" toda hora; ela avisa quem escolheu aquela hora ----------
create extension if not exists pg_net;
select cron.unschedule('aviso-diario') where exists (select 1 from cron.job where jobname = 'aviso-diario');
select cron.schedule('aviso-diario', '0 * * * *', $$
  select net.http_post(
    url := 'https://ljwutprqpcnhtzgzdmgp.supabase.co/functions/v1/aviso-diario',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-segredo', (select valor from public.push_config where chave = 'segredo')),
    body := '{}'::jsonb
  );
$$);
