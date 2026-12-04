# Cantina Firenze — protótipo funcional (PDV + app)

Protótipo de teste com dados fictícios. O PDV roda no navegador do Elgin M10 e o app no navegador do celular. Os dois leem e gravam no mesmo banco (Supabase), então um pedido feito no app aparece na fila do PDV em poucos segundos.

## Estrutura

```
index.html          página inicial com os dois links
pdv/index.html      PDV: Caixa, Pedidos e Resumo
app/index.html      App: Início, Pedir, Carteira e Controles
assets/config.js    URL e chave pública do Supabase (você cria a partir de config.example.js)
assets/config.example.js  modelo do config.js
assets/common.js    funções compartilhadas
assets/common.css   estilos compartilhados
assets/logo.png
assets/icon-*.png   ícones do PDV instalado
pdv/manifest.json   instalação do PDV em tela cheia
pdv/sw.js           service worker mínimo (sem cache)
app/manifest.json   instalação do app no celular
app/sw.js           service worker mínimo (sem cache)
supabase/schema.sql tabelas, regras e dados de exemplo
supabase/002_fechamento.sql  fechamento de caixa (rodar uma vez, depois do schema.sql)
assets/qrcode.js    gerador de QR Code (biblioteca MIT de Kazuhiko Arase)
netlify.toml
```

Não há etapa de build: são arquivos estáticos em JavaScript ES5, sem dependências.

## Atenção: há três arquivos `index.html`

Cada um fica na sua pasta e eles não são intercambiáveis. A primeira linha de cada arquivo diz qual é:

- `index.html` (raiz): página inicial com os dois links.
- `pdv/index.html`: o PDV.
- `app/index.html`: o app.

Para atualizar, copie a pasta inteira por cima do repositório, mantendo a estrutura. O pacote não traz `assets/config.js`, então a sua configuração não é sobrescrita.

## Como colocar no ar

1. **Banco:** no Supabase, abra o projeto `cantina_dom_bosco`, vá em SQL Editor, cole o conteúdo de `supabase/schema.sql` e execute. O script pode ser executado de novo para zerar os dados de teste (ele apaga e recria as tabelas do protótipo).
2. **Configuração:** copie `assets/config.example.js` para `assets/config.js` e preencha `SUPABASE_URL` e `SUPABASE_KEY` com a URL do projeto e a chave pública (publishable ou anon). Nunca use a chave secreta (service_role).
3. **Netlify:** importe o repositório. Deixe o comando de build vazio e o diretório de publicação como a raiz (`.`).
4. **Endereços:** `https://SEU-SITE.netlify.app/pdv/` no M10 e `https://SEU-SITE.netlify.app/app/` no celular.

## PDV em tela cheia no M10

- A página do PDV usa `width=1280` no viewport, então o navegador reduz o layout para caber na tela do M10 em vez de ampliá-lo.
- **Instalar (recomendado):** no Chrome do M10, abra `/pdv/`, toque nos três pontos > "Adicionar à tela inicial" ou "Instalar aplicativo". Aberto pelo ícone, o PDV ocupa a tela inteira, em paisagem, sem barra de endereço.
- **Sem instalar:** toque em "Tela cheia" na barra lateral do PDV. O navegador sai da tela cheia ao recarregar a página.
- O `pdv/sw.js` não guarda nada em cache; ele existe só para permitir a instalação.

## Impressão no M10

- Os botões "Imprimir comprovante", "Imprimir QR Code" e "Imprimir fechamento" montam um cupom na largura do papel e abrem a impressão do navegador.
- A largura do papel vem de `CUPOM_LARGURA_MM` em `assets/config.js` (58 por padrão; use 80 se a bobina for de 80 mm). `PIX_CHAVE` é a chave mostrada no QR Code simulado. As duas linhas são opcionais.
- O navegador só imprime em impressoras que o Android oferece na tela de impressão. Se a impressora interna do M10 não aparecer nessa tela, a página web não tem como acioná-la; nesse caso o caminho é um aplicativo Android que use o SDK da Elgin.
- O QR Code de Pix é simulado: contém só um texto e não realiza pagamento.

## Fechamento de caixa

- Rode `supabase/002_fechamento.sql` uma vez no SQL Editor (não apaga dados).
- Em Resumo > Fechar caixa, informe o dinheiro contado; o sistema compara com o dinheiro recebido nas vendas do dia e grava o fechamento.
- Não há abertura de caixa (troco inicial) e o fechamento não bloqueia novas vendas.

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
- Sem cancelamento ou estorno.
