-- Fichas ANS: CPF e dia fixo de vencimento (rodar depois de recebimento.sql)
-- cpf: só os números. dia_venc: vazio = parcelas a cada "prazoDias" da loja; 1 a 31 = todo mês nesse dia
-- (nos meses mais curtos, cai no último dia do mês). As duas colunas aceitam vazio para que as cópias de
-- segurança antigas, feitas antes delas existirem, continuem podendo ser restauradas.
alter table public.clientes add column if not exists cpf text;
alter table public.clientes add column if not exists dia_venc smallint;
alter table public.clientes drop constraint if exists clientes_dia_venc_valido;
alter table public.clientes add constraint clientes_dia_venc_valido check (dia_venc is null or dia_venc between 1 and 31);
alter table public.clientes drop constraint if exists clientes_cpf_valido;
alter table public.clientes add constraint clientes_cpf_valido check (cpf is null or cpf = '' or cpf ~ '^[0-9]{11}$');

create or replace function public.cliente_salvar(p_id uuid, p_campos jsonb, p_criar boolean default false)
returns public.clientes language plpgsql set search_path = public as $$
declare r public.clientes; l uuid := private.loja_id();
begin
  update public.clientes c set
    nome           = case when p_campos ? 'nome'           then p_campos->>'nome'           else c.nome end,
    telefone       = case when p_campos ? 'telefone'       then p_campos->>'telefone'       else c.telefone end,
    cpf            = case when p_campos ? 'cpf'            then nullif(p_campos->>'cpf', '') else c.cpf end,
    rua            = case when p_campos ? 'rua'            then p_campos->>'rua'            else c.rua end,
    numero_casa    = case when p_campos ? 'numero_casa'    then p_campos->>'numero_casa'    else c.numero_casa end,
    bairro         = case when p_campos ? 'bairro'         then p_campos->>'bairro'         else c.bairro end,
    cidade         = case when p_campos ? 'cidade'         then p_campos->>'cidade'         else c.cidade end,
    referencia     = case when p_campos ? 'referencia'     then p_campos->>'referencia'     else c.referencia end,
    obs            = case when p_campos ? 'obs'            then p_campos->>'obs'            else c.obs end,
    dia_venc       = case when p_campos ? 'dia_venc'       then nullif(p_campos->>'dia_venc', '')::smallint else c.dia_venc end,
    proxima_visita = case when p_campos ? 'proxima_visita' then nullif(p_campos->>'proxima_visita', '')::date else c.proxima_visita end
  where c.id = p_id
  returning * into r;
  if found or not p_criar then return r; end if;

  insert into public.clientes (id, owner, numero, nome, telefone, cpf, rua, numero_casa, bairro, cidade, referencia, obs, dia_venc, proxima_visita, criado_em)
  values (
    p_id, l,
    (select coalesce(max(numero), 0) + 1 from public.clientes where owner = l),
    coalesce(p_campos->>'nome', ''), coalesce(p_campos->>'telefone', ''), nullif(p_campos->>'cpf', ''), coalesce(p_campos->>'rua', ''),
    coalesce(p_campos->>'numero_casa', ''), coalesce(p_campos->>'bairro', ''), coalesce(p_campos->>'cidade', ''),
    coalesce(p_campos->>'referencia', ''), coalesce(p_campos->>'obs', ''),
    nullif(p_campos->>'dia_venc', '')::smallint,
    nullif(p_campos->>'proxima_visita', '')::date,
    coalesce(nullif(p_campos->>'criado_em', '')::date, current_date)
  )
  returning * into r;
  return r;
end $$;
revoke execute on function public.cliente_salvar(uuid, jsonb, boolean) from public, anon;
grant execute on function public.cliente_salvar(uuid, jsonb, boolean) to authenticated;
