-- Cantina Firenze — protótipo funcional (PDV + app)
-- Rode este arquivo inteiro no SQL Editor do projeto cantina_dom_bosco.
-- Pode ser rodado de novo: ele recria as tabelas do protótipo e os dados de exemplo.
-- ATENÇÃO: acesso aberto para teste. Use somente dados fictícios.

drop view if exists public.alunos_view;
drop table if exists public.movimentos, public.pedido_itens, public.pedidos, public.alunos, public.produtos cascade;

create table public.produtos (
  id bigint generated always as identity primary key,
  nome text not null,
  categoria text not null check (categoria in ('salgados','lanches','bebidas','doces','refeicoes')),
  preco_centavos integer not null check (preco_centavos >= 0),
  ativo boolean not null default true,
  ordem integer not null default 0
);

create table public.alunos (
  id bigint generated always as identity primary key,
  nome text not null,
  turma text not null,
  familia text,
  saldo_centavos integer not null default 0,
  limite_diario_centavos integer,
  categorias_bloqueadas text[] not null default '{}'
);

create table public.pedidos (
  id bigint generated always as identity primary key,
  numero bigint generated always as identity (start with 101),
  origem text not null check (origem in ('app','balcao')),
  aluno_id bigint references public.alunos(id),
  retirada text,
  status text not null check (status in ('novo','preparo','pronto','entregue')),
  forma_pagamento text not null check (forma_pagamento in ('carteira','dinheiro','pix','cartao')),
  total_centavos integer not null,
  recebido_centavos integer,
  troco_centavos integer,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);
create index pedidos_criado_em_idx on public.pedidos (criado_em);
create index pedidos_aluno_idx on public.pedidos (aluno_id);

create table public.pedido_itens (
  id bigint generated always as identity primary key,
  pedido_id bigint not null references public.pedidos(id) on delete cascade,
  produto_id bigint references public.produtos(id),
  nome text not null,
  quantidade integer not null check (quantidade > 0),
  preco_centavos integer not null
);
create index pedido_itens_pedido_idx on public.pedido_itens (pedido_id);

create table public.movimentos (
  id bigint generated always as identity primary key,
  aluno_id bigint not null references public.alunos(id),
  tipo text not null check (tipo in ('compra','recarga')),
  valor_centavos integer not null,
  descricao text not null,
  pedido_id bigint references public.pedidos(id) on delete set null,
  criado_em timestamptz not null default now()
);
create index movimentos_aluno_idx on public.movimentos (aluno_id, criado_em);

-- Leitura aberta; escrita somente pelas funções abaixo.
alter table public.produtos enable row level security;
alter table public.alunos enable row level security;
alter table public.pedidos enable row level security;
alter table public.pedido_itens enable row level security;
alter table public.movimentos enable row level security;

create policy "leitura aberta (teste)" on public.produtos for select to anon, authenticated using (true);
create policy "leitura aberta (teste)" on public.alunos for select to anon, authenticated using (true);
create policy "leitura aberta (teste)" on public.pedidos for select to anon, authenticated using (true);
create policy "leitura aberta (teste)" on public.pedido_itens for select to anon, authenticated using (true);
create policy "leitura aberta (teste)" on public.movimentos for select to anon, authenticated using (true);

grant select on public.produtos, public.alunos, public.pedidos, public.pedido_itens, public.movimentos to anon, authenticated;

-- Início do dia no fuso de Campo Grande.
create or replace function public.inicio_do_dia() returns timestamptz
language sql stable set search_path = public as $$
  select date_trunc('day', now() at time zone 'America/Campo_Grande') at time zone 'America/Campo_Grande';
$$;

-- Alunos com o gasto do dia (para calcular o limite restante).
create view public.alunos_view with (security_invoker = true) as
select a.*,
  coalesce((select -sum(m.valor_centavos) from public.movimentos m
            where m.aluno_id = a.id and m.tipo = 'compra' and m.criado_em >= public.inicio_do_dia()), 0)::integer as gasto_hoje_centavos
from public.alunos a;
grant select on public.alunos_view to anon, authenticated;

-- Cria um pedido (app ou balcão). Os preços vêm sempre da tabela de produtos.
-- p_itens: [{"produto_id": 1, "qtd": 2}, ...]
create or replace function public.criar_pedido(
  p_origem text, p_aluno_id bigint, p_retirada text, p_forma text, p_itens jsonb, p_recebido integer default null
) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_total integer;
  v_aluno public.alunos%rowtype;
  v_pedido public.pedidos%rowtype;
  v_gasto integer;
  v_bloq text;
begin
  if p_origem not in ('app','balcao') then raise exception 'Origem inválida'; end if;
  if p_forma not in ('carteira','dinheiro','pix','cartao') then raise exception 'Forma de pagamento inválida'; end if;
  if p_itens is null or jsonb_typeof(p_itens) <> 'array' or jsonb_array_length(p_itens) = 0 then raise exception 'Pedido sem itens'; end if;
  if p_origem = 'app' and (p_forma <> 'carteira' or p_aluno_id is null) then raise exception 'Pedidos pelo app são pagos com a carteira do aluno'; end if;

  if exists (
    select 1 from jsonb_to_recordset(p_itens) as i(produto_id bigint, qtd integer)
    left join public.produtos p on p.id = i.produto_id and p.ativo
    where p.id is null or i.qtd is null or i.qtd < 1 or i.qtd > 50
  ) then raise exception 'Item inválido no pedido'; end if;

  select sum(p.preco_centavos * i.qtd)::integer into v_total
  from jsonb_to_recordset(p_itens) as i(produto_id bigint, qtd integer)
  join public.produtos p on p.id = i.produto_id;

  if p_aluno_id is not null then
    select * into v_aluno from public.alunos where id = p_aluno_id for update;
    if not found then raise exception 'Aluno não encontrado'; end if;
    select p.categoria into v_bloq
    from jsonb_to_recordset(p_itens) as i(produto_id bigint, qtd integer)
    join public.produtos p on p.id = i.produto_id
    where p.categoria = any (v_aluno.categorias_bloqueadas) limit 1;
    if v_bloq is not null then raise exception 'Categoria bloqueada pelo responsável'; end if;
  end if;

  if p_forma = 'carteira' then
    if p_aluno_id is null then raise exception 'Pagamento com carteira exige aluno identificado'; end if;
    if v_total > v_aluno.saldo_centavos then raise exception 'Saldo insuficiente'; end if;
    if v_aluno.limite_diario_centavos is not null then
      select coalesce(-sum(valor_centavos), 0)::integer into v_gasto from public.movimentos
      where aluno_id = p_aluno_id and tipo = 'compra' and criado_em >= public.inicio_do_dia();
      if v_gasto + v_total > v_aluno.limite_diario_centavos then raise exception 'Compra acima do limite diário'; end if;
    end if;
  end if;

  if p_forma = 'dinheiro' and coalesce(p_recebido, 0) < v_total then raise exception 'Valor recebido menor que o total'; end if;

  insert into public.pedidos (origem, aluno_id, retirada, status, forma_pagamento, total_centavos, recebido_centavos, troco_centavos)
  values (p_origem, p_aluno_id, nullif(p_retirada, ''),
          case when p_origem = 'app' then 'novo' else 'preparo' end,
          p_forma, v_total,
          case when p_forma = 'dinheiro' then p_recebido end,
          case when p_forma = 'dinheiro' then p_recebido - v_total end)
  returning * into v_pedido;

  insert into public.pedido_itens (pedido_id, produto_id, nome, quantidade, preco_centavos)
  select v_pedido.id, p.id, p.nome, i.qtd, p.preco_centavos
  from jsonb_to_recordset(p_itens) as i(produto_id bigint, qtd integer)
  join public.produtos p on p.id = i.produto_id;

  if p_forma = 'carteira' then
    update public.alunos set saldo_centavos = saldo_centavos - v_total where id = p_aluno_id;
    insert into public.movimentos (aluno_id, tipo, valor_centavos, descricao, pedido_id)
    values (p_aluno_id, 'compra', -v_total,
            (case when p_origem = 'app' then 'Pedido pelo app' else 'Compra no balcão' end) || ' nº ' || v_pedido.numero,
            v_pedido.id);
  end if;

  return to_jsonb(v_pedido);
end;
$$;

-- Avança o pedido: novo -> preparo -> pronto -> entregue.
create or replace function public.avancar_pedido(p_id bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_pedido public.pedidos%rowtype;
begin
  update public.pedidos set
    status = case status when 'novo' then 'preparo' when 'preparo' then 'pronto' when 'pronto' then 'entregue' else status end,
    atualizado_em = now()
  where id = p_id returning * into v_pedido;
  if not found then raise exception 'Pedido não encontrado'; end if;
  return to_jsonb(v_pedido);
end;
$$;

-- Recarga SIMULADA (sem pagamento real).
create or replace function public.recarregar_carteira(p_aluno_id bigint, p_valor integer, p_forma text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_aluno public.alunos%rowtype;
begin
  if p_valor is null or p_valor < 100 or p_valor > 50000 then raise exception 'Valor de recarga inválido'; end if;
  update public.alunos set saldo_centavos = saldo_centavos + p_valor where id = p_aluno_id returning * into v_aluno;
  if not found then raise exception 'Aluno não encontrado'; end if;
  insert into public.movimentos (aluno_id, tipo, valor_centavos, descricao)
  values (p_aluno_id, 'recarga', p_valor, 'Recarga simulada (' || case when p_forma = 'cartao' then 'cartão' else 'Pix' end || ')');
  return to_jsonb(v_aluno);
end;
$$;

-- Limite diário (null = sem limite) e categorias bloqueadas.
create or replace function public.atualizar_controles(p_aluno_id bigint, p_limite integer, p_bloqueadas text[]) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_aluno public.alunos%rowtype;
begin
  if p_limite is not null and (p_limite < 0 or p_limite > 100000) then raise exception 'Limite inválido'; end if;
  if exists (select 1 from unnest(coalesce(p_bloqueadas, '{}')) c where c not in ('salgados','lanches','bebidas','doces','refeicoes')) then
    raise exception 'Categoria inválida';
  end if;
  update public.alunos set limite_diario_centavos = p_limite, categorias_bloqueadas = coalesce(p_bloqueadas, '{}')
  where id = p_aluno_id returning * into v_aluno;
  if not found then raise exception 'Aluno não encontrado'; end if;
  return to_jsonb(v_aluno);
end;
$$;

revoke execute on function public.criar_pedido(text, bigint, text, text, jsonb, integer) from public;
revoke execute on function public.avancar_pedido(bigint) from public;
revoke execute on function public.recarregar_carteira(bigint, integer, text) from public;
revoke execute on function public.atualizar_controles(bigint, integer, text[]) from public;
grant execute on function public.criar_pedido(text, bigint, text, text, jsonb, integer) to anon, authenticated;
grant execute on function public.avancar_pedido(bigint) to anon, authenticated;
grant execute on function public.recarregar_carteira(bigint, integer, text) to anon, authenticated;
grant execute on function public.atualizar_controles(bigint, integer, text[]) to anon, authenticated;
grant execute on function public.inicio_do_dia() to anon, authenticated;

-- Dados de exemplo (fictícios).
insert into public.produtos (nome, categoria, preco_centavos, ordem) values
  ('Pão de queijo', 'salgados', 450, 1),
  ('Coxinha', 'salgados', 700, 2),
  ('Esfiha de carne', 'salgados', 700, 3),
  ('Empada de frango', 'salgados', 750, 4),
  ('Misto quente', 'lanches', 900, 5),
  ('Sanduíche natural', 'lanches', 1200, 6),
  ('Pizza brotinho', 'lanches', 1200, 7),
  ('Suco natural 300 ml', 'bebidas', 800, 8),
  ('Água mineral', 'bebidas', 350, 9),
  ('Achocolatado', 'bebidas', 500, 10),
  ('Café com leite', 'bebidas', 500, 11),
  ('Brigadeiro', 'doces', 400, 12),
  ('Bolo de cenoura (fatia)', 'doces', 650, 13),
  ('Salada de frutas', 'doces', 800, 14),
  ('Prato do dia', 'refeicoes', 2200, 15),
  ('Marmita kids', 'refeicoes', 1800, 16);

insert into public.alunos (nome, turma, familia, saldo_centavos, limite_diario_centavos, categorias_bloqueadas) values
  ('Ana Clara Souza', '5º B', 'demo', 4250, 3000, '{}'),
  ('Pedro Henrique Lima', '7º A', 'demo', 800, 2500, '{doces}'),
  ('Marina Oliveira', '3º C', null, 6000, 2000, '{}'),
  ('Lucas Ferreira', '9º A', null, 1575, null, '{}'),
  ('Sofia Martins', '5º B', null, 3320, 2500, '{}');
