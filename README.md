# Cantina Firenze — protótipo funcional (PDV + app)

Protótipo de teste com dados fictícios. O PDV roda no navegador do Elgin M10 e o app no navegador do celular. Os dois leem e gravam no mesmo banco (Supabase), então um pedido feito no app aparece na fila do PDV em poucos segundos.

## Estrutura

```
index.html          página inicial com os dois links
pdv/index.html      PDV: Caixa, Pedidos e Resumo
app/index.html      App: Início, Pedir, Carteira e Controles
assets/config.js    URL e chave pública do Supabase (preencher)
assets/common.js    funções compartilhadas
assets/common.css   estilos compartilhados
assets/logo.png
supabase/schema.sql tabelas, regras e dados de exemplo
netlify.toml
```

Não há etapa de build: são arquivos estáticos em JavaScript ES5, sem dependências.

## Como colocar no ar

1. **Banco:** no Supabase, abra o projeto `cantina_dom_bosco`, vá em SQL Editor, cole o conteúdo de `supabase/schema.sql` e execute. O script pode ser executado de novo para zerar os dados de teste (ele apaga e recria as tabelas do protótipo).
2. **Configuração:** em `assets/config.js`, preencha `SUPABASE_URL` e `SUPABASE_KEY` com a URL do projeto e a chave pública (publishable ou anon). Nunca use a chave secreta (service_role).
3. **Netlify:** importe o repositório. Deixe o comando de build vazio e o diretório de publicação como a raiz (`.`).
4. **Endereços:** `https://SEU-SITE.netlify.app/pdv/` no M10 e `https://SEU-SITE.netlify.app/app/` no celular.

## Roteiro de teste

1. No celular (app): Início > Pedir lanche (Ana Clara) > adicione itens > Ver pedido > Confirmar.
2. No M10 (PDV): o selo de Pedidos mostra 1 novo. Abra Pedidos e toque em Aceitar, Marcar pronto e Entregar.
3. No celular: a tela do pedido acompanha cada mudança de status.
4. No M10: Caixa > venda avulsa em dinheiro (confira o troco) e venda com Identificar aluno (carteira, saldo, limite e categoria bloqueada).
5. No celular: Carteira (recarga simulada e extrato) e Controles (limite e bloqueios). As mudanças valem no PDV.

## Como funciona

- As telas consultam o banco a cada 3 segundos (`INTERVALO_MS` em `config.js`). É consulta periódica, não conexão em tempo real, para funcionar em navegador antigo.
- Toda gravação passa por funções do banco, que validam saldo, limite diário, categorias bloqueadas e calculam os preços no servidor: `criar_pedido`, `avancar_pedido`, `recarregar_carteira` e `atualizar_controles`.
- Pedido do app entra como "novo"; venda do balcão entra direto em "preparo".
- O app mostra os alunos da família `demo` (coluna `familia` da tabela `alunos`). Outra família: `/app/?familia=nome`.

## Limites deste protótipo

- **Sem login.** Qualquer pessoa com o link lê os dados e pode criar pedidos, avançar status, recarregar e mudar limites. Use somente dados fictícios.
- Recarga, Pix e cartão são simulados; não há pagamento real.
- Sem impressão de comprovante, cancelamento ou estorno.
