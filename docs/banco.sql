-- Estrutura do banco no Supabase (rodar uma vez no SQL Editor)
-- Uma linha por mês (e uma para a meta), do mesmo jeito que o app salva no navegador

create table public.registros (
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  chave text not null,             -- ex: fluxo_2026_09 ou fluxo_meta
  dados jsonb not null,
  atualizado_em timestamptz not null default now(),
  primary key (user_id, chave)
);

-- Trava: cada conta só enxerga e mexe nos próprios dados
alter table public.registros enable row level security;

create policy "ver os meus" on public.registros
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "criar os meus" on public.registros
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "editar os meus" on public.registros
  for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "apagar os meus" on public.registros
  for delete to authenticated using ((select auth.uid()) = user_id);

-- Só quem está logado acessa a tabela
revoke all on public.registros from anon;
grant select, insert, update, delete on public.registros to authenticated;

-- Tarefa diária (.github/workflows/manter-supabase-ativo.yml) para o plano grátis não pausar o projeto.
-- O Supabase só conta como atividade quando o banco trabalha de verdade, então a tarefa grava a
-- data numa tabela de uma linha só. Nenhum dado de usuário é lido ou alterado.
create table if not exists public.manter_ativo_log (
  id smallint primary key default 1 check (id = 1),
  ultima_vez timestamptz not null default now(),
  vezes bigint not null default 0
);

alter table public.manter_ativo_log enable row level security;
revoke all on public.manter_ativo_log from anon, authenticated;

-- Roda com as permissões de quem criou (security definer): quem chama não acessa a tabela diretamente
create or replace function public.manter_ativo()
returns integer
language sql
volatile
security definer
set search_path = ''
as $$
  insert into public.manter_ativo_log (id, ultima_vez, vezes)
  values (1, now(), 1)
  on conflict (id) do update
    set ultima_vez = now(), vezes = public.manter_ativo_log.vezes + 1;
  select 1;
$$;

revoke all on function public.manter_ativo() from public;
grant execute on function public.manter_ativo() to anon;
