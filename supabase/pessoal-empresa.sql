-- Fichas ANS: separar o que é da empresa e o que é pessoal (rodar depois de meu-salario.sql)
-- Cada lançamento do financeiro e cada conta a pagar ganha um grupo: 'empresa' (padrão) ou 'pessoal'.
-- No "Meu salário", tudo que é pessoal conta como dinheiro que a dona tirou da empresa.
alter table public.financeiro add column if not exists grupo text not null default 'empresa';
alter table public.contas_pagar add column if not exists grupo text not null default 'empresa';
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'financeiro_grupo_check') then
    alter table public.financeiro add constraint financeiro_grupo_check check (grupo in ('empresa','pessoal'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'contas_pagar_grupo_check') then
    alter table public.contas_pagar add constraint contas_pagar_grupo_check check (grupo in ('empresa','pessoal'));
  end if;
end $$;
