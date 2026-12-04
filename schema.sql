-- =====================================================================
-- Controle de Pendências — estrutura do banco (Supabase / Postgres)
-- Cole este arquivo inteiro no SQL Editor do Supabase e clique em "Run".
-- Pode ser executado mais de uma vez sem apagar dados.
-- =====================================================================

-- ---------- Pendências ----------
create table if not exists public.pendencias (
  id            uuid primary key default gen_random_uuid(),
  codigo        text not null default '',              -- "id" que vem no CSV
  cliente       text not null check (length(btrim(cliente)) > 0),
  setor         text not null check (length(btrim(setor)) > 0),
  descricao     text not null default '',
  responsavel   text not null default '',
  vencimento    date not null,                          -- tipo date: o banco também recusa datas inexistentes
  concluida     boolean not null default false,
  concluida_em  date,
  criado_em     timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);

-- Um mesmo código não pode existir duas vezes (proteção extra, além da checagem da tela)
create unique index if not exists pendencias_codigo_unico
  on public.pendencias (lower(codigo)) where codigo <> '';
create index if not exists pendencias_vencimento_idx on public.pendencias (vencimento);

create or replace function public.tocar_atualizado_em()
returns trigger language plpgsql set search_path = public as $$
begin
  new.atualizado_em := now();
  return new;
end $$;

drop trigger if exists pendencias_atualizado_em on public.pendencias;
create trigger pendencias_atualizado_em
  before update on public.pendencias
  for each row execute function public.tocar_atualizado_em();

-- ---------- Histórico de importações (relatório de duplicados e inválidos) ----------
create table if not exists public.importacoes (
  id            bigint generated always as identity primary key,
  arquivo       text not null,
  modo          text not null check (modo in ('add', 'rep')),
  linhas_lidas  integer not null,
  importados    integer not null,
  duplicados    jsonb not null default '[]'::jsonb,
  invalidos     jsonb not null default '[]'::jsonb,
  criado_em     timestamptz not null default now()
);

-- ---------- Configurações (data de referência) ----------
create table if not exists public.configuracoes (
  chave text primary key,
  valor text not null
);
insert into public.configuracoes (chave, valor)
values ('data_referencia', '2026-11-30')
on conflict (chave) do nothing;

-- ---------- Importação em uma única transação ----------
-- Se qualquer registro falhar, nada é gravado (nem a substituição da base).
create or replace function public.importar_pendencias(p_modo text, p_registros jsonb, p_relatorio jsonb)
returns integer
language plpgsql
security invoker
set search_path = public
as $$
declare
  n integer;
begin
  if p_modo not in ('add', 'rep') then
    raise exception 'Modo de importação inválido: %', p_modo;
  end if;

  if p_modo = 'rep' then
    delete from public.pendencias where true;
  end if;

  insert into public.pendencias (codigo, cliente, setor, descricao, responsavel, vencimento, concluida)
  select coalesce(r.codigo, ''), r.cliente, r.setor, coalesce(r.descricao, ''),
         coalesce(r.responsavel, ''), r.vencimento, coalesce(r.concluida, false)
  from jsonb_to_recordset(coalesce(p_registros, '[]'::jsonb))
       as r(codigo text, cliente text, setor text, descricao text, responsavel text, vencimento date, concluida boolean);
  get diagnostics n = row_count;

  insert into public.importacoes (arquivo, modo, linhas_lidas, importados, duplicados, invalidos)
  values (coalesce(p_relatorio->>'arquivo', 'arquivo.csv'), p_modo,
          coalesce((p_relatorio->>'lidas')::integer, 0), n,
          coalesce(p_relatorio->'dup', '[]'::jsonb), coalesce(p_relatorio->'inv', '[]'::jsonb));
  return n;
end $$;

-- ---------- Limpar a base ----------
create or replace function public.limpar_base()
returns void
language plpgsql
security invoker
set search_path = public
as $$
begin
  delete from public.pendencias where true;
  delete from public.importacoes where true;
end $$;

-- ---------- Segurança (Row Level Security) ----------
-- ATENÇÃO: estas regras deixam qualquer pessoa com o link do site ler e alterar os dados.
-- Servem para o sistema de demonstração com clientes fictícios. Para dados reais,
-- veja a seção "Restringir acesso" do README.
alter table public.pendencias    enable row level security;
alter table public.importacoes   enable row level security;
alter table public.configuracoes enable row level security;

drop policy if exists "acesso_app" on public.pendencias;
create policy "acesso_app" on public.pendencias
  for all to anon, authenticated using (true) with check (true);

drop policy if exists "acesso_app" on public.importacoes;
create policy "acesso_app" on public.importacoes
  for all to anon, authenticated using (true) with check (true);

drop policy if exists "acesso_app" on public.configuracoes;
create policy "acesso_app" on public.configuracoes
  for all to anon, authenticated using (true) with check (true);

grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on public.pendencias, public.importacoes, public.configuracoes to anon, authenticated;
grant usage, select on all sequences in schema public to anon, authenticated;
grant execute on function public.importar_pendencias(text, jsonb, jsonb) to anon, authenticated;
grant execute on function public.limpar_base() to anon, authenticated;
