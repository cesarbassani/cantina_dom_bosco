-- Cantina Firenze — fechamento de caixa.
-- Rode este arquivo UMA vez no SQL Editor, depois do schema.sql. Ele não apaga nenhum dado.
-- (Se você rodar o schema.sql de novo para zerar os testes, rode este arquivo em seguida.)

create table if not exists public.fechamentos (
  id bigint generated always as identity primary key,
  criado_em timestamptz not null default now(),
  fechado_por text,
  vendas integer not null,
  total_centavos integer not null,
  carteira_centavos integer not null,
  dinheiro_centavos integer not null,
  pix_centavos integer not null,
  cartao_centavos integer not null,
  contado_centavos integer not null,
  diferenca_centavos integer not null
);

alter table public.fechamentos enable row level security;
drop policy if exists "leitura aberta (teste)" on public.fechamentos;
create policy "leitura aberta (teste)" on public.fechamentos for select to anon, authenticated using (true);
grant select on public.fechamentos to anon, authenticated;

-- Registra o fechamento do dia: soma as vendas de hoje e compara o dinheiro esperado com o contado.
create or replace function public.fechar_caixa(p_contado integer, p_fechado_por text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v public.fechamentos%rowtype;
begin
  if p_contado is null or p_contado < 0 or p_contado > 10000000 then raise exception 'Valor contado inválido'; end if;
  insert into public.fechamentos (fechado_por, vendas, total_centavos, carteira_centavos, dinheiro_centavos, pix_centavos, cartao_centavos, contado_centavos, diferenca_centavos)
  select nullif(trim(coalesce(p_fechado_por, '')), ''),
         count(*)::integer,
         coalesce(sum(total_centavos), 0)::integer,
         coalesce(sum(total_centavos) filter (where forma_pagamento = 'carteira'), 0)::integer,
         coalesce(sum(total_centavos) filter (where forma_pagamento = 'dinheiro'), 0)::integer,
         coalesce(sum(total_centavos) filter (where forma_pagamento = 'pix'), 0)::integer,
         coalesce(sum(total_centavos) filter (where forma_pagamento = 'cartao'), 0)::integer,
         p_contado,
         (p_contado - coalesce(sum(total_centavos) filter (where forma_pagamento = 'dinheiro'), 0))::integer
  from public.pedidos where criado_em >= public.inicio_do_dia()
  returning * into v;
  return to_jsonb(v);
end;
$$;

revoke execute on function public.fechar_caixa(integer, text) from public;
grant execute on function public.fechar_caixa(integer, text) to anon, authenticated;
