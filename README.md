# Mods GTA San Andreas: Dev Remoto

Mod single player para GTA SA 1.0 US, feito em MoonLoader (Lua).
Carreira de programador, celular DevPhone (apps, banco Ipê Bank, Tinder), carros e combustível, imóveis, documentos e multas, idiomas e mercados no exterior.

## Pré-requisitos
- GTA SA 1.0 US em `D:\GTA San Andreas` (confirmado)
- ASI Loader e CLEO 4 (já instalados)
- **MoonLoader v.026.5-beta** (zip oficial: https://blast.hk/moonloader/download.php?archive)
- **mimgui v1.7.1** (https://github.com/THE-FYP/mimgui) em `moonloader/lib/mimgui/`
- `d3dx9_43.dll` (DirectX 9 de junho de 2010, x86) na pasta do jogo

## Instalação
Já está feita em `D:\GTA San Andreas`: MoonLoader, mimgui, `d3dx9_43.dll` e o script.
Depois de mudar o script no projeto, rode `instalar.bat` para copiá-lo de novo para o jogo.

## Como jogar
| Ação | Como |
|------|------|
| Criar a estação de trabalho | Fique onde quer sentar, olhando para onde o monitor deve ficar, e digite o cheat `DEVAQUI` |
| Usar o PC (DevOS) | Chegue perto do marcador e aperte **Y** |
| Durante o expediente | Letras: resolver tarefas · **Y**: pausar e voltar ao PC · **C**: tomar café |
| Celular | **P** (a pé ou sentado no PC). Atende ligações. Tecla configurável em `tecla_celular` no JSON |
| Levantar | Botão "Desligar e levantar" no PC |
| Recarregar o layout | Cheat `DEVRELOAD` |
| Marcar a porta de casa (entregas) | Cheat `DEVPORTA`, a pé, do lado de fora da porta |
| Pegar encomenda / usar notebook montado | **Y** perto da caixa / do notebook |

## Sistemas
**Carreira.** Níveis Júnior → Pleno (6 meses) → Sênior (18) → Tech Lead (36). Um expediente completo vale 1 mês de experiência e paga 1 salário mensal.
Você só pode se candidatar a vagas do seu nível.

**Processo seletivo.** Candidatura → triagem (resposta por e-mail em 1 a 3h) → teste técnico (minigame de digitação no PC) →
entrevista (3 perguntas; na gringa, em inglês) → proposta (aceitar, recusar ou pedir +10%/+20%).
Cada resultado é revelado numa **roleta** com a chance real. Máximo de 3 processos ao mesmo tempo.

**E-mail e recrutadores.** Propostas diretas que pagam mais (15 a 45%), com jornada menor ou bônus de entrada.
Elas expiram em 1 ou 2 dias e podem ser usadas como **contraproposta** na empresa atual. Cuidado com **golpes** que cobram "taxa de cadastro".

**Contratos.** CLT (líquido 85% + VR, plano de saúde, 13º + 1/3 de férias por ano, rescisão em layoff) ou PJ (líquido 94%, ~30% a mais no bruto, sem benefícios).
A gringa é sempre PJ, em US$ x5, e exige inglês Intermediário (Pleno) ou Avançado (Sênior/Lead). Jornadas de 8h, 6h ou 4h.

**Desempenho.** Tarefas surgem durante o expediente (bug, feature, code review, reunião).
A satisfação do chefe sobe com entregas e cai com falhas e faltas (mais de 1 dia seguido).
A avaliação a cada 6 meses dá aumento ou advertência; com 2 advertências, você é demitido.
Há eventos aleatórios (internet cai, deploy de sexta, hackathon...) e layoffs ocasionais.

**Atributos.** Energia (café recupera; a 0 você não trabalha), reputação (mais propostas e mais chance na triagem),
inglês (cursos pagos estudados no PC) e experiência por área.

**Loja.** Notebook, segundo monitor, internet fibra, cadeira ergonômica, cafeteira e café.

**DevShop (loja virtual).** Vitrine com estoque do dia, preços reais e ilustração de cada produto. Pagamento por Pix,
crédito à vista ou parcelado sem juros (1 parcela por dia de jogo; **1 dia de jogo = 1 mês**). O pedido passa por
aprovado → separando → saiu para entrega → na porta. Um **entregador de verdade** (NPC de moto ou van) leva até a porta
marcada com `DEVPORTA` (sem porta marcada, a caixa fica ao lado da estação). Itens: notebook (estação de trabalho portátil,
montada no chão em qualquer lugar), notebook gamer, monitor, cadeira, cafeteira, Smart TV, power bank, energético, café
e internet fibra (assinatura com mensalidade).

**Concessionárias e garagem.** Três lojas reais do mapa (zona de ~40 m, aperte **Y** a pé): Otto's Autos e Wang Cars (San Fierro) e
Vegas Car Show (Las Venturas), com 26 carros nativos e preços reais. Pagamento por Pix, cartão (até 12x) ou **financiamento**
(entrada mínima de 20%, até 60 parcelas diárias, juros pelo score, crédito negado se a parcela não couber na renda).
Seguro opcional (0,5% do preço por mês; indeniza 90% do valor em perda total), depreciação por mês e estado, revenda a 88% do valor
e quitação antecipada. O carro nasce na sua frente, com placa Mercosul, e fica salvo onde você o deixar (some ao se afastar e volta
ao chegar perto). App **Meu Carro** no celular: valor, estado, km, GPS, seguro, quitar e vender. Parcela atrasada 3 vezes: o banco retoma.
Para adicionar carros baixados: `moonloader/lib/devremoto/carros_catalogo.lua` (basta acrescentar uma linha).

**Freelas.** Para quem está desempregado: 2 a 4h, pagam na entrega e dão metade da experiência.

**DevPhone 17 Pro Max (tecla P).** Celular com moldura, ilha dinâmica (notificações e ligações), tela de bloqueio com
Face ID, papéis de parede e bateria (carrega sentado no PC). Apps:
- **Telefone:** ligar para a mãe ou para o chefe (pedir aumento com roleta, avisar falta). Recrutadores e o chefe também ligam;
  ao atender, o CJ pega o celular (animação nativa do jogo).
- **Zap:** conversas com mãe, chefe, banco e clientes, com respostas rápidas. Inclui o golpe do "troquei de número".
- **E-mail, DevLink (vagas e perfil), Trabalho e Loja:** as mesmas funções do PC. O teste técnico só pode ser feito no PC.
- **Ipê Bank e Bolsa:** o banco completo (abaixo).
- **Mapa:** salve locais e marque no GPS do jogo.
- **Corrida:** motorista leva você (fade e teletransporte) até um local salvo, a estação ou o ponto marcado no mapa.
- **Rango:** delivery que recupera vida e energia.
- **Agenda:** prazos de processos, propostas, entregas e fatura.
- **Saúde, Calculadora e Ajustes:** papel de parede, sons, economia de bateria.

**Ipê Bank.**
- **Conta e carteira:** a conta é separada da carteira (o dinheiro do GTA). O salário cai na conta, que fica protegida quando o CJ
  morre ou é preso. Depósito e saque pelo app.
- **Níveis da conta por patrimônio:** Básica → Gold ($15 mil) → Platinum ($75 mil) → Black ($300 mil) → Infinite ($1,5 milhão).
  Cada nível dá mais limite, cashback, rendimento e desconto em corridas e delivery, e libera investimentos.
- **Cartão de crédito:** fatura fecha a cada 7 dias e vence 3 dias depois. Tem débito automático e cashback; atrasar cobra 12% de juros e derruba o score.
- **Score de crédito (0 a 1000):** define o limite do cartão e os juros do **empréstimo** (10 parcelas diárias, quitação com desconto).
- **Investimentos:** Poupança, CDB, Tesouro (carência de 5 dias), Fundo Black, ações (5 empresas) e cripto (2 moedas).
  Os preços oscilam a cada hora de jogo, com notícias que fazem o mercado subir ou cair. **Dá para ganhar ou perder.**
- **Caixinhas:** objetivos como casa, carro, viagem ou fazenda, que rendem.
- **Extrato único:** salário, compras, investimentos e golpes.

## Sistemas adicionais
**Calendário.** 1 mês financeiro = 5 dias de jogo; a data exibida usa meses naturais de 30 dias ("2 Fev", "ano 2"). O salário do mês é pago de uma vez no fim do mês.
Dá para pular até o fim do expediente (tecla **F** durante a sessão). Tarefas surgem ~4 por hora de jogo.

**Idiomas e mercados.** Cursos de inglês, francês, alemão e mandarim; vagas em cada país, na moeda local com conversão (ex.: franco suíço ≈ 7x o real).

**Carros e combustível.** Autonomia por carro (`combustivel.lua`: `K_AUTONOMIA`): econômicos rodam mais, picapes/esportivos menos
(Ranger ≈ 30 km). Dirigir agressivo gasta mais. Postos reais do mapa (tecla **Y**). Carros baixados entram em `carros_catalogo.lua`.

**Imóveis.** Compra, aluguel, venda e reforma (arquiteta pelo Zap, editor de decoração), apartamentos nativos e de mod (Eclipse Towers).
Salvar o jogo: dentro da sua casa, no marcador de saída, **H**. Casas de alto padrão nos condomínios de Juniper Hollow e Palisades
são marcadas no jogo (veja cheats).

**Documentos e multas.** CNH com pontos (pagar para remover), radares físicos no mapa com aviso do limite, suspensão e infrações.

**Necessidades e rolê.** Cinco barras (fome, sono, higiene, diversão, social) formam o **humor**, que muda o apelo no Tinder; fome ou sono
no fundo gastam energia. Rango mata a fome; dormir em casa (app Saúde) recupera o sono. Nas praias de Santa Maria e Verona aparece gente
(mais no fim de semana e de dia), um ambulante e o menu do rolê (**Y**): banho de mar, vôlei, pôr do sol, milho e água de coco.
App **Rolê** no celular lista as atividades, horários e GPS. Para criar mais lazer, edite `atividades_catalogo.lua`.

**Namoro.** App Tinder: perfis com personalidade (6 nativas do jogo + gerados), conversa pelo Zap, encontros marcados com busca em casa.
As fotos dos perfis vêm de `python tools/baixar_fotos_skins.py` (sem elas aparece um retrato desenhado).

## Cheats
| Cheat | Efeito |
|-------|--------|
| `DEVAQUI` | cria a estação de trabalho onde você está |
| `DEVPORTA` | marca a porta de casa para as entregas |
| `DEVHOL` / `DEVPAL` | marca uma casa de alto padrão em Juniper Hollow / Palisades (a pé, fora, de frente para a porta) |
| `DEVCASARM` | remove a última casa marcada |
| `DEVRELOAD` | recarrega o layout |
| `DEVTESTE` | menu de teste |

## Testes e verificação
```
python tools/checar_sintaxe.py      # sintaxe de todos os .lua (inclui o limite de 60 upvalues do LuaJIT)
python tools/testar_<nome>.py       # suítes (precisa do pacote lupa): logica, banco_celular, imoveis, carros, combustivel, ...
```
Antes de publicar uma mudança: rode a checagem de sintaxe e todos os `testar_*.py`, depois `instalar.bat`.

## Salários (fontes)
- Local: [Pesquisa Salarial de Programadores 2025, Código Fonte TV](https://www.mestresdaweb.com.br/tecnologias/quanto-ganha-um-programador-salario-de-programador-atualmente)
  (médias: Jr R$ 4.154, Pleno R$ 7.841, Sênior R$ 15.635, Lead R$ 19.290).
  Faixas no jogo: Jr R$ 2-5 mil, Pleno 5-10 mil, Sênior 10-19 mil, Lead 16-26 mil (PJ +30%).
- Gringa: [TechFX Global Salary 2025](https://tookn.io/brazilian-developer-earnings-us-companies/) (Pleno ~US$ 4.575/mês, Sênior ~US$ 6.930/mês).
  Faixas no jogo: Pleno US$ 3-6 mil, Sênior 5,5-9 mil, Lead 8-12 mil.
- Todos os números ficam em `moonloader/lib/devremoto/dados.lua`.

## Ajustes de layout (`D:\GTA San Andreas\moonloader\config\dev_remoto.json`)
- `sentar.{frente,direita,z,rot}`: posição do personagem sentado.
- `objetos[]`: móveis. `"ativo": false` desliga um móvel.
- `som_notificacao`: ID de som das notificações (0 desliga).
- `celular_tamanho`: altura do celular em fração da tela (padrão 0.70).
- `celular_animacao`: o CJ tira o celular do bolso, segura e guarda (true/false).

**Dica:** use no jogo a mesma proporção do monitor (ex.: 1600x900 em monitor 16:9). Com 1280x1024 num monitor 16:9, a imagem
inteira (e o celular) fica esticada para os lados.

## Logs para enviar quando der problema
`D:\GTA San Andreas\moonloader\moonloader.log`

## Estrutura
```
moonloader/dev_remoto.lua           integração com o jogo (estação, animações, teclas, relógio, dinheiro)
moonloader/lib/devremoto/
  dados.lua                         balanceamento (salários, chances, tempos, textos)
  carreira.lua                      núcleo: níveis, contratos, satisfação, avaliações, 13º, demissões
  processo.lua                      vagas, processo seletivo, propostas, recrutadores, golpes, freelas
  trabalho.lua                      expediente, energia, tarefas, eventos, estudo
  loja.lua · email.lua · sim.lua    loja/cursos, caixa de e-mail, orquestração e migração do save
  banco.lua                         Ipê Bank: conta, níveis, cartão, empréstimo, score, investimentos, caixinhas
  celular_logica.lua                bateria, Zap, ligações, locais, corridas, delivery, agenda
  util.lua · json.lua
  ui/tema.lua                       visual e componentes (cartões, etiquetas, barras, roleta)
  ui/paginas.lua                    páginas do DevOS (usadas no PC e no celular)
  ui/pc.lua                         janela do PC
  ui/celular.lua · ui/apps.lua      DevPhone (moldura, ilha, bloqueio, tela inicial, ligações) e apps
  ui/icones.lua · ui/banco_ui.lua   ícones vetoriais e app do Ipê Bank
  ui/modais.lua                     roleta, teste técnico, entrevista
  ui/hud.lua                        painel do expediente, tarefa ativa e notificações
  carros.lua · combustivel.lua      garagem, financiamento, consumo e postos
  imoveis*.lua                      imóveis (catálogo, lógica, mundo 3D, editor de decoração)
  documentos.lua · radares_mundo.lua CNH, multas e radares
  namoro*.lua · ui/tinder_ui.lua    sistema de namoro
docs/                               API do MoonLoader/mimgui e notas verificadas do jogo
tools/verificar_api.py              confere se toda função usada existe no mimgui/MoonLoader
tools/testar_logica.py              testes da carreira (LuaJIT via lupa)
tools/testar_banco_celular.py       testes do banco e da lógica do celular
tools/testar_ui.py                  executa toda a interface com um imgui falso
tools/testar_script.py              integração do script com stubs do jogo
tools/render_moveis.py              desenha os modelos do jogo (para alinhar mesa/cadeira)
tools/preview_celular.py            gera imagens do celular a partir do código real (tools/out/)
instalar.bat                        copia o mod para o GTA
```

## Créditos
Imagens de modelos de ped: arte do jogo (Rockstar), baixadas à parte. O modelo de referência "Jeep Compass 2026" (Sketchfab, CC Attribution 4.0) será creditado
aqui se alguma parte dele for usada no Mod 3.
