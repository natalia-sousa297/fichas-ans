# Fichas ANS — sistema para vender a comerciantes

Site com login. Cada comerciante cria a própria conta e vê só os próprios clientes.
Contas novas ficam "aguardando liberação" até você receber o PIX e liberar na aba **Conta > Licenças**.

## Arquivos

- `index.html`: o sistema inteiro
- `sw.js`: guarda o sistema no celular para abrir sem internet
- `vendor/`: bibliotecas do Supabase e do PDF, guardadas junto com o site para funcionar sem internet
- `config.js`: endereço e chave do Supabase, valor, chave PIX e WhatsApp de contato
- `supabase/schema.sql`: banco de dados com as regras de privacidade
- `supabase/correcao-seguranca.sql`: rodar logo depois do `schema.sql` (tira as funções internas da API)
- `supabase/funcionarios.sql`: funcionários e gravação por lançamento
- `supabase/backups.sql`: cópias automáticas diárias
- `supabase/logo.sql`: logo de cada loja
- `supabase/rota.sql`: ordem da rota
- `supabase/recebimento.sql`: guarda quem recebeu cada pagamento, para o recebimento do dia
- `supabase/cpf-vencimento.sql`: CPF e dia fixo de vencimento de cada cliente
- `supabase/financeiro.sql`: aba Financeiro, só para a administração
- `supabase/contas-e-avisos.sql`: contas a pagar e aviso diário no celular
- `supabase/meu-salario.sql`: plano do "Meu salário", só para a administração
- `supabase/pessoal-empresa.sql`: separa lançamentos e contas em Empresa ou Pessoal
- `supabase/cnpj.sql`: rodar por último (CNPJ do cliente)
- `supabase/functions/aviso-diario/index.ts`: função que envia o aviso no celular, chamada de hora em hora pelo banco
- Logo: cada loja escolhe a sua em **Conta > Logo da loja** (fica no banco). Loja nova começa sem logo, só com o nome. No rodapé aparece "Desenvolvido por Empresa ANS".
- `icon.svg`, `manifest.webmanifest`: ícone do aplicativo e instalação no celular

## Passos para colocar no ar (para o Claude da próxima sessão)

1. Aplicar como migração, nesta ordem: `supabase/schema.sql`, `supabase/correcao-seguranca.sql`, `supabase/funcionarios.sql`, `supabase/backups.sql`, `supabase/logo.sql`, `supabase/rota.sql`, `supabase/recebimento.sql`, `supabase/cpf-vencimento.sql`, `supabase/financeiro.sql`, `supabase/contas-e-avisos.sql`, `supabase/meu-salario.sql`, `supabase/pessoal-empresa.sql` e `supabase/cnpj.sql`.
   Depois publicar a função `supabase/functions/aviso-diario` (sem exigir login, verify_jwt = false), gerar um par de chaves VAPID e preencher uma vez a tabela `push_config` como explicado em `contas-e-avisos.sql`. A chave pública vai em `config.js` (`vapidPublica`). A chave privada e o segredo ficam só no banco, nunca no repositório.
2. Rodar os avisos de segurança (get_advisors) e corrigir o que aparecer. Ficam avisos esperados de funções que pessoas logadas podem chamar: `admin_set_status`, `funcionario_convidar`, `funcionario_remover`, `backup_agora`, `backup_restaurar` e `push_inscrever`. Cada uma confere dentro dela quem está chamando. Também são esperados: `push_config` sem regras (de propósito, só o servidor lê) e `pg_net` no esquema public (a extensão não pode ser movida).
3. Preencher `config.js` com a URL do projeto e a chave publishable. Pedir à usuária o valor, a chave PIX, o nome do PIX e o WhatsApp de contato. Não inventar esses dados.
4. Criar um repositório no GitHub da usuária e publicar pelo GitHub Pages, a partir da raiz da branch `main`. O arquivo `.nojekyll` já está incluído.
5. Pedir à usuária para configurar no painel do Supabase, em Authentication > URL Configuration, o Site URL e o Redirect URL com o endereço do GitHub Pages.
6. A usuária cria a conta dela pelo site. Depois rode o comando abaixo, trocando pelo e-mail dela:

```sql
update public.profiles set is_admin = true, status = 'ativo', liberado_em = now() where email = 'EMAIL-DELA';
```

## Como funciona a venda

1. O comerciante abre o link e cria a conta, informando o nome da loja, o WhatsApp, o e-mail e uma senha.
2. Ele confirma o e-mail e vê a tela com o valor e a chave PIX.
3. Ele paga e manda o comprovante pelo WhatsApp.
4. Você abre **Conta > Licenças** e toca em **Liberar**. O acesso vale para sempre: é pagamento único.
5. Se precisar, dá para **Bloquear** o acesso depois.

## Até quantas vezes
- Cada produto da venda pode ser dividido de 1x até **18x** (antes era até 12x). O número fica em `MAX_VEZES` no `index.html`.

## CNPJ, desconto e arquivar compra (só a administração)
- **CNPJ**: em Editar ficha aparece o campo CNPJ (coluna `cnpj` em `clientes`, só números). Aparece na ficha, no PDF e na busca.
- **Dar desconto** (na ficha, quando tem saldo): baixa o saldo, mas não entra como dinheiro recebido (não aparece no Recebido, no Recebimento do dia nem no Financeiro). Fica gravado como um pagamento com `desconto: true`.
- **Arquivar** (no histórico, em cada compra que ainda tem valor a receber): para quando você sabe que não vai receber mais. A compra some das cobranças, visitas e do "a receber", mas fica no histórico. Grava `arquivada: { em, pago }` na compra: só o que já tinha sido pago dela continua contando. **Desarquivar** volta a cobrar. O aviso no celular faz a mesma conta.

## Venda à vista (todas as contas)
- Na tela **Visitas**, o botão **Venda à vista** abre duas opções:
  - **Sem ficha (venda na rua)**: a venda fica guardada numa ficha especial da loja chamada "Vendas à vista (sem ficha)". Dá para escrever o nome de quem comprou, se quiser.
  - **Para um cliente que já tem ficha**: digite o nome do cliente.
- Na ficha do cliente também tem o botão **Venda à vista para ...**. Em **Nova venda** dá para escolher **A prazo** ou **À vista**.
- Na venda à vista não tem vencimento nem parcelas: escolhe a forma de pagamento (dinheiro, PIX ou cartão) e o valor já entra como recebido no dia. Aparece no "Recebido hoje", no "Vendido" e no Financeiro, junto com os recebidos das fichas.
- Não muda o saldo nem as parcelas que o cliente já devia. Excluir a venda à vista também tira o pagamento dela.
- Como fica gravado: a compra tem `avista: true` (e `comprador`, se tiver nome), e o pagamento tem `venda` com o id da compra. A ficha especial tem o id `a715a000` + o resto do id da loja. O aviso no celular (`supabase/functions/aviso-diario`) faz a mesma conta.

## Funcionários

1. A dona abre **Conta > Funcionários** e cadastra o nome e o e-mail do funcionário.
2. O funcionário abre o link, toca em **Criar conta**, escolhe **Sou funcionário** e usa o mesmo e-mail.
3. Ele vê as visitas e as fichas, cadastra clientes, recebe pagamentos e marca visitas. Não vê os totais da loja, não baixa a cópia de segurança e não exclui nem corrige lançamentos. Lançar vendas só se a dona marcar **Funcionários podem lançar vendas**.
4. Essas travas valem no banco de dados, não só na tela.
5. Para tirar o acesso, toque em **Remover**. Para devolver, **Devolver acesso**.
6. Funcionário não paga licença. Se a loja for bloqueada, os funcionários dela também perdem o acesso.

## Financeiro (só a administração)

1. A aba **Financeiro** aparece só para a conta de administração (`is_admin`). As lojas que compraram o sistema não veem a aba, e o banco recusa qualquer leitura ou gravação delas nessa tabela.
2. **Lançar**: saída ou entrada, valor, data, conta (Caixa, Banco, PIX…), categoria e descrição. Toque num lançamento para corrigir ou excluir.
3. O painel mostra entradas, saídas e saldo do mês, saldo em caixa (tudo até o fim do mês escolhido), gráfico dos últimos 12 meses, onde o dinheiro saiu por categoria, saldo por conta e a lista do mês.
4. **Contar os recebimentos das fichas como entrada**: os pagamentos recebidos nas fichas entram sozinhos, um total por dia, como "Fichas". Desmarque se preferir lançar à mão.
5. Para começar com o dinheiro que já existe, lance uma **Entrada** com a categoria "Saldo inicial".
6. Abaixo dos totais aparece a conta do saldo: **sobrou do mês anterior + entradas do mês − saídas do mês = saldo em caixa**. Se o dinheiro de verdade estiver diferente, lance a diferença com a categoria **Ajuste de saldo** (não conta como ganho nem como despesa no Meu salário).
7. As cópias automáticas da madrugada guardam só as fichas. Para guardar o financeiro, use o botão **Planilha** de vez em quando.

## Contas a pagar (dentro do Financeiro)

1. **+ Conta**: descrição, valor, vencimento, categoria, conta de onde sai e se **repete todo mês**.
2. A lista mostra as atrasadas (em vermelho), as que vencem hoje e as dos próximos 30 dias. **Ver todas** mostra o resto.
3. **Pagar**: toque uma vez, confira o valor e toque de novo em **Confirmar**. A conta vira uma saída no Financeiro. Se ela repete todo mês, a do mês seguinte é criada sozinha.
4. **Desfazer** (em "Pagas") volta a conta para a lista e apaga a saída e a conta do mês seguinte criada no pagamento.
5. **Agenda**: abre o Google Agenda com o lembrete já preenchido (mensal, se a conta repete). É só tocar em Salvar lá.

## Contas (aba só da administração)
- A aba **Contas** mostra as contas a pagar mês a mês, em **grupos** (ex.: Cartão Isaac, Casa). As setas trocam de mês; as bolinhas em cima filtram por grupo.
- O quadro escuro mostra o total do mês, quanto falta pagar, quanto vai para cada grupo e os próximos meses (toque num mês para ir até ele).
- **+ Novo grupo**: nome, a quem pagar, dia do vencimento, Empresa ou Pessoal e a cor. Os grupos ficam guardados em `profiles.config.grupos` (lista com id, nome, pessoa, dia, cor, tipo).
- Uma conta é do grupo quando a categoria tem o nome do grupo. Contas com categoria "Cartão Nome" ou nome começando com "Cartão Nome -" formam um grupo sozinhas, mesmo sem cadastrar.
- **Nova conta**: parcelada (cria uma conta por mês, com "(3/6)" no fim do nome), só neste mês, ou fixa todo mês.
- A caixinha marca como paga (toque duas vezes) e vira uma saída no Financeiro. **Marcar tudo pago** paga o grupo todo do mês. O ✎ edita ou apaga a conta (e, se quiser, as próximas parcelas dela).
- No Financeiro ficou só um resumo das contas (vencidas e da semana), que abre a aba Contas.

## Empresa e Pessoal (dentro do Financeiro)

1. Todo lançamento e toda conta a pagar é da **Empresa** ou **Pessoal**. Escolha no topo do formulário.
2. No Financeiro, os botões **Tudo / Empresa / Pessoal** mostram só o que você escolher (totais, gráfico, contas a pagar e lançamentos). O saldo em caixa é um só, porque o dinheiro é o mesmo.
3. Ao pagar uma conta pessoal, a saída também fica como Pessoal.
4. No Meu salário, tudo que é Pessoal conta como dinheiro que você tirou da empresa. As contas pessoais que ainda vencem no mês aparecem em destaque, para você guardar o valor.

## Meu salário (dentro do Financeiro, só a administração)

1. No topo do Financeiro, toque em **Meu salário**. A conta é feita **por semana** (de segunda a domingo). As setas trocam de semana.
2. Tudo que entra na empresa é dividido assim (padrão): **30% seu salário, 50% mercadoria, 10% reserva, 10% lucro da empresa**. O lucro da empresa paga as contas da empresa (gasolina, luz) e o resto fica guardado.
3. O cartão de cima diz **quanto tirar nesta semana**. Fica vermelho se você tirou mais do que os seus 30%.
4. **Tirei meu salário** lança uma saída "Meu salário" já com o valor da semana. **Paguei conta pessoal** é para conta sua paga com dinheiro da empresa: conta como parte do salário. "Você tirou" = tudo que é Pessoal + o que foi lançado como Meu salário.
5. **Mudar %** troca as porcentagens. O lucro é o que sobra (100 − salário − mercadoria − reserva).
6. Embaixo tem a tabela das semanas do mês, com o total do mês.
7. Como fica gravado: na tabela `fin_plano`, a coluna `salario` guarda a **porcentagem** do salário (antes era um valor fixo por mês; 0 = 30%). `merc` e `reserva` são as outras porcentagens.
8. Entradas com a categoria "Saldo inicial", "Ajuste" ou "Empréstimo" não contam como dinheiro ganho.
9. Na conta da administração, as entradas de janeiro a novembro de 2026 vieram do app antigo. Os recebimentos das fichas entram sozinhos só a partir de 01/12/2026 (coluna `fichas_desde` em `fin_plano`), para nada ser contado duas vezes.
10. As lojas que usam o sistema não veem nada disso.

## Aviso no celular

1. Em **Conta > Aviso no celular**, escolha o horário e toque em **Ligar aviso**. O celular pede permissão: toque em Permitir.
2. Todo dia, no horário escolhido, chega um aviso com as fichas a cobrar naquele dia (e, para a administração, as contas a pagar que vencem ou estão atrasadas). Se não houver nada, não chega aviso.
3. No iPhone, primeiro adicione o sistema à Tela de Início (Compartilhar > Adicionar à Tela de Início) e abra por lá.
4. O aviso vale para a conta que o ligou naquele celular. **Sair** da conta desliga o aviso. Funcionários recebem só a quantidade de fichas, sem valores.

## Totais por mês, dia ou período

1. Na tela **Visitas**, a dona vê o quadro **Ver totais por**: **Mês**, **Dia** ou **Período** (de uma data até outra).
2. Os totais mudam conforme a escolha:
   - **A receber**: parcelas que vencem no período e ainda não foram pagas. Escolhendo um mês que ainda vai chegar, dá para ver quanto vai entrar.
   - **Recebido**: pagamentos registrados no período.
   - **Vendido**: vendas lançadas no período.
   - **Já vencido até hoje** não muda com o filtro: é tudo o que está atrasado.
3. Logo abaixo aparece o saldo de todas as fichas.
4. Quando o sistema é aberto, os totais começam no mês atual.

## CPF e vencimento das parcelas

1. Em **Editar ficha** há o campo **CPF** (opcional). O sistema confere se o número é válido. O CPF aparece na ficha, no PDF da compra e na planilha, e dá para buscar o cliente pelo CPF.
2. Também em **Editar ficha**, em **Vencimento das parcelas**, escolha para cada cliente:
   - **A cada 30 dias** (o padrão da loja, definido em **Conta > Prazo**), ou
   - **Todo dia X de cada mês** (ex.: todo dia 10). Nos meses mais curtos, o dia 29, 30 ou 31 cai no último dia do mês.
3. Na hora da venda, o campo **Parcelas** já vem com a escolha do cliente e pode ser mudado ali; a mudança fica salva na ficha.
4. Com dia fixo, o 1º vencimento sugerido é o primeiro dia escolhido que fique a pelo menos 15 dias da venda. Dá para trocar a data.
5. Compras já lançadas não mudam sozinhas. Para acertar uma, abra a ficha, toque no lápis da compra e salve: as parcelas passam para o dia fixo.

## Mudar de conta

1. Em **Conta > Mudar de conta** ficam as contas que já entraram neste celular. Toque em **Usar** para passar para outra sem digitar a senha.
2. **Entrar com outra conta** abre a tela de entrar. A conta atual continua guardada para voltar depois.
3. Os clientes e os lançamentos de cada conta ficam separados. Lançamentos que ainda não foram enviados por falta de internet continuam guardados e são enviados quando aquela conta for aberta de novo.
4. Mudar de conta precisa de internet. Se a conta ficou muito tempo sem uso, o sistema pede a senha dela de novo.
5. **Sair desta conta** tira a conta do celular; para voltar a ela, é preciso digitar a senha.

## Recebimento do dia

1. Na tela **Visitas** aparece o quadro **Recebido hoje** com o total e quantos pagamentos entraram. Toque em **Ver o dia**.
2. A tela mostra cada pagamento do dia com a hora, a forma (dinheiro, PIX ou cartão), quem recebeu e a observação. Em cima ficam o total e quanto entrou em cada forma.
3. Use as setas ou a data para ver outro dia.
4. A dona vê os pagamentos de todos e pode filtrar por pessoa, para conferir o dinheiro que cada funcionário trouxe. O funcionário vê só o que ele mesmo recebeu.
5. **Enviar no WhatsApp** ou **Copiar** gera o resumo do dia em texto, para o funcionário mandar para a dona no fim do dia.
6. Na hora de receber, escolha a forma de pagamento. O sistema lembra a última usada.
7. Quem recebeu é gravado pelo banco, não pelo celular, então ninguém lança no nome de outra pessoa. Pagamentos lançados antes desta opção aparecem como "Sem registro" e sem forma.

## Sem internet

Depois de abrir uma vez com internet, o sistema abre sem internet no mesmo celular, com a última cópia das fichas. Vendas, pagamentos e clientes novos ficam guardados no celular e são enviados sozinhos quando a internet volta. O aviso no topo mostra quantos lançamentos faltam enviar. Não saia da conta enquanto houver lançamentos para enviar.

## Limites do plano grátis do Supabase

- Cerca de 50 mil usuários e 500 MB de banco. Dá para muitas lojas, porque cada ficha é pequena.
- Projetos grátis são **pausados depois de 7 dias sem nenhum acesso**. Com os comerciantes usando todo dia, isso não acontece. Se acontecer, basta reativar o projeto no painel do Supabase.
- O plano grátis não tem backup automático do Supabase. Por isso o próprio banco guarda, toda madrugada (03:00), uma cópia de cada loja ativa quando algo mudou, e mantém 30 dias. A dona vê, baixa e restaura essas cópias em **Conta > Cópias de segurança**.
- Essas cópias ficam no mesmo Supabase. Para ter uma cópia fora dele, o sistema lembra a dona uma vez por semana de tocar em **Enviar para o Drive**.
