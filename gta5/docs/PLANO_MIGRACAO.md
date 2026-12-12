# Plano de migração: Vida Real do GTA SA para o GTA 5

Status: **rascunho para aprovação**. Nada foi instalado no jogo nem alterado no projeto do SA por causa deste plano.

## 1. Princípios

1. **O projeto do SA não é tocado.** Ele continua funcionando e com os testes passando. O GTA 5 vive em `gta5/`.
2. **Devagar e com prova.** Cada fase termina com um teste no jogo e só seguimos quando ele passa.
3. **Primeiro provar a ferramenta, depois construir.** A escolha do motor de script (seção 4) é decidida com teste na sua máquina, não no papel.
4. **Só modo história.** Nada roda no GTA Online.
5. **Backup antes de mexer na pasta do jogo.** Toda instalação é reversível (renomear em vez de apagar, como fizemos com o Menyoo).

## 2. O que temos no SA hoje

Contei os arquivos de `moonloader/lib/devremoto` e classifiquei cada um.

| Camada | Arquivos | Linhas | Chama o jogo? | O que acontece na migração |
|---|---|---|---|---|
| Lógica pura (carreira, banco, carros, imóveis, documentos, namoro, processo, sim, trabalho…) | 20 | ~5.750 | Não | Reaproveitada quase inteira |
| Catálogos (carros, imóveis, atividades, namoro, fazendas) | 6 | ~500 | Não | Refeitos com dados do GTA 5 (modelos e endereços) |
| Mundo (`*_mundo.lua`, `imoveis_decor`, `radares_mundo`) | 7 | ~1.600 | Sim | Reescrita com as funções do GTA 5 |
| Orquestrador (`dev_remoto.lua`: laço principal, PC, carros vivos, entregas) | 1 | ~2.500 | Sim | Reescrito, seguindo a mesma estrutura |
| Interface mimgui (celular, PC, banco, concessionária…) | 21 | ~4.500 | Só mimgui | **Maior trabalho:** o GTA 5 não tem mimgui |
| Testes (`tools/testar_*.py`, Lua via lupa) | 15 | — | Não | Continuam valendo para a lógica pura |

**Achados importantes:**
- A lógica pura não usa nada exclusivo do LuaJIT (nada de `ffi`, `bit`, `setfenv`, `goto`). Ela roda em qualquer Lua 5.1+.
- Só dois módulos puros guardam dados do mapa do SA: `imoveis.lua` (a casa da família em Dillimore) e `combustivel.lua` (a lista de postos com coordenadas). Esses dados precisam sair do código e ir para catálogos por jogo.
- Os catálogos usam IDs numéricos de modelo do SA (ex.: 611, 668). No GTA 5 os modelos são nomes (ex.: `seashark`, `boattrailer`, `waldp`).

## 3. O ambiente do GTA 5 na sua máquina

- Jogo: Steam, **GTA V Legacy 1.0.3889.0**, em `F:\GTA\steamapps\common\Grand Theft Auto V`.
- Já instalado e funcionando: Script Hook V 3889.0, OpenIV.asi, Menyoo 2.0 e o carro add-on `waldp` (Fortuner).
- Não existe MoonLoader nem mimgui no GTA 5. Precisamos de outro "motor" para rodar nossos scripts.
- O GTA 5 tem duas edições (Legacy e Enhanced) com ferramentas diferentes. **O plano é só para a Legacy**, que é a sua.
- Na máquina já existem o .NET SDK 10 e o Visual Studio, então dá para compilar C# e C++ se for preciso.

## 4. Decisão principal: qual motor de script

| | A. Lua (LuaJIT) com LuaV | B. C# com ScriptHookVDotNet (SHVDN) | C. C++ puro com o SDK do Script Hook V |
|---|---|---|---|
| Reaproveita a lógica pura | Sim, sem mudar | Só reescrevendo em C#, ou rodando Lua dentro do C# (MoonSharp) | Embutindo LuaJIT nós mesmos |
| Reaproveita os testes (lupa) | Sim | Só se a lógica continuar em Lua | Sim |
| Comunidade e documentação | Pequena: plugin de janeiro de 2026, 1 autor, ~3 mil downloads, código MIT | Grande: o padrão dos mods de script, com LemonUI para menus | Grande, mas tudo é feito à mão |
| Risco conhecido | Projeto pode ser abandonado (mitigação: o código é MIT, dá para compilar nossa própria versão) | **Bug aberto (#1805): o GTA 5 3889 fecha ao carregar o modo história com o SHVDN.** O mantenedor só conseguiu reproduzir mudando o idioma e a região do Windows, que é o caso de um PC em português | Muito mais código para escrever |
| Interface | Desenhar com funções do jogo (retângulo, texto, imagem) | LemonUI para menus e `CustomSprite` para imagens em PNG | Desenhar com funções do jogo |

**Recomendação:** testar **A e B** na Fase 0 e decidir pelo resultado. O celular próprio (seção 5) funciona com qualquer um dos dois. Se o LuaV funcionar bem, ele é o preferido: mantém o projeto inteiro em Lua e reaproveita a lógica e os testes como estão. Se for o C#, a lógica pura continua em Lua, rodando dentro dele (MoonSharp). C só se A e B falharem.

## 5. Interface (a parte mais trabalhosa)

- O mimgui não existe no GTA 5. Injetar ImGui no DirectX do jogo é possível, mas causa crashes e briga com overlays (Steam, ReShade). **Não vamos fazer isso.**
- **Celular (decidido em 7 dez 2026): um celular nosso, com a cara do celular do GTA 5.**
  - O aparelho na mão do Franklin, a animação de levantar o celular e o som vêm das funções nativas do jogo que criam o celular na mão (as mesmas que o celular do jogo usa).
  - A tela usa o **mesmo desenho do celular do jogo** (o Scaleform `CELLPHONE_IFRUIT`): tela inicial com ícones, listas, cabeçalho, botões de baixo e mensagens. Nós abrimos uma cópia própria desse desenho e preenchemos com os nossos dados. Não mexemos no celular do jogo nem em endereços de memória, então atualizações não quebram.
  - Onde o desenho do jogo não tem um tipo de tela (ex.: gráfico da Bolsa), desenhamos por cima com retângulos, textos e imagens, nas mesmas cores.
  - O celular do jogo continua na seta para cima; o nosso abre numa tecla nossa (configurável). Enquanto o nosso está aberto, o do jogo fica bloqueado.
  - Limite: a tela inicial só tem os ícones que já existem no desenho do jogo. Cada app nosso usa o ícone mais parecido (ex.: o ícone de internet para o DevLink). Ícones novos só desenhando por cima.
- O resto da interface (PC, concessionária, posto) usa um **kit próprio** desenhado com as funções do jogo (retângulos, textos e imagens), no estilo dos menus do GTA 5. Ele terá a mesma ideia do nosso `ui/tema.lua` (botão, título, barra, cartão), e cada tela é portada uma por vez, olhando a do SA.

## 6. Como cada sistema vira no GTA 5

| Sistema do SA | No GTA 5 | Reaproveitamento |
|---|---|---|
| Carreira, processo seletivo, e-mail, freelas, idiomas | Igual (lógica pura) | Alto |
| PC / estação de trabalho | O GTA 5 tem animação nativa de sentar e mexer no computador. Estação marcada com um comando, como o `DEVAQUI` | Lógica alta, mundo novo |
| Celular e apps | Celular próprio com o desenho do celular do GTA 5; mesmos apps | Lógica alta, telas novas |
| Ipê Bank, score, investimentos | Igual. A carteira vira o dinheiro do personagem do GTA 5 | Alto |
| Concessionárias e garagem | Catálogo novo (nomes de modelo do GTA 5, add-ons como `waldp`). Lojas reais do mapa (ex.: Premium Deluxe Motorsport). Garagem persistente reescrita | Lógica alta, catálogo e mundo novos |
| Combustível e postos | O GTA 5 não tem combustível: nosso sistema funciona igual. Postos com coordenadas de Los Santos | Lógica alta, dados novos |
| Imóveis | O modo história tem poucos imóveis, mas os interiores de apartamentos do Online podem ser carregados. Catálogo novo | Lógica alta, catálogo e mundo novos |
| Documentos, CNH, radares | Igual; radares com coordenadas novas | Alto |
| Namoro / Tinder | Igual; encontros em lugares do GTA 5 | Lógica alta, lugares novos |
| Lazer (praia, bar, academia) | Praia de Vespucci, academia de Muscle Sands, bares | Lógica alta, catálogo novo |
| Reboque e jet ski | O GTA 5 tem reboques e jet ski nativos (`boattrailer`, `seashark`) e funções próprias de engate | Muito mais simples que no SA |
| Necessidades (desligado no SA) | Fica desligado por enquanto | — |

## 7. Estrutura de pastas proposta

```
gta5/
  README.md             o que é e como instalar
  docs/                 este plano, notas do jogo e resultados dos testes
  lua/                  (se A) código específico do GTA 5: mundo, interface e catálogos do GTA 5
  src/                  (se B) projeto C#
  tools/                instalar no jogo, testes e verificações
```

**Lógica compartilhada sem duplicar:** a lógica pura continua em `moonloader/lib/devremoto`. O GTA 5 lê esses arquivos e coloca os catálogos dele **na frente** no caminho de busca, então `carros_catalogo` do GTA 5 substitui o do SA sem mexer no SA. Antes disso, os dados de mapa de `imoveis.lua` e `combustivel.lua` saem para catálogos (com teste no SA para garantir que nada mudou).

**Save separado:** o GTA 5 terá seu próprio arquivo de save, com o mesmo formato da carreira. Importar a carreira do SA fica como opção para depois.

## 8. Fases

Cada fase só começa quando a anterior passou no teste.

### Fase 0: prova de conceito (nada do projeto ainda)
Objetivo: escolher o motor e provar o celular, sem risco.
1. Backup: anotar o estado da pasta do jogo (lista de arquivos).
2. **LuaV:** script de teste que escreve na tela, grava e lê um JSON e faz `require` de 3 módulos puros (`util`, `carreira`, `banco`).
3. **Celular (no LuaV):** com uma tecla, o Franklin levanta o celular e a tela mostra a tela inicial do desenho do jogo com 3 ícones nossos e uma lista ao abrir um deles.
4. **SHVDN nightly (Legacy):** verificar se o modo história carrega (bug #1805) e repetir o passo 2 em C#.
5. Anotar o resultado em `gta5/docs/fase0_resultado.md` e decidir o motor. Preferência: o LuaV, se passar, porque mantém tudo em Lua.

**Pronto quando:** sabemos qual motor funciona no seu PC, com prova.

### Fase 1: fundação
- Estrutura `gta5/`, script de instalação, log de erros, laço principal e relógio do jogo ligado à lógica (`sim`).
- Separar os dados de mapa de `imoveis.lua` e `combustivel.lua` (com teste no SA).
- Save do GTA 5 (gravar e carregar).
- **Pronto quando:** o save grava e carrega, e o relógio de jogo avança a carreira.

### Fase 2: celular e apps principais
- Celular próprio com a cara do GTA 5 (seção 5): tela inicial, navegação e voltar.
- Apps **Ipê Bank**, **Trabalho** e **Meu Carro**, nessa ordem. Depois E-mail e DevLink.
- Avisos (salário, fatura) nas notificações do canto da tela do próprio jogo.
- **Pronto quando:** você abre o celular do Franklin e usa o banco com o saldo importado do SA.

### Fase 3: trabalho no PC
- Estação de trabalho, sentar no PC, expediente, tarefas e pular expediente.
- **Pronto quando:** você trabalha um dia inteiro e recebe.

### Fase 4: carros
- Catálogo do GTA 5 (com o `waldp`), concessionária, compra, garagem persistente, combustível e postos.

### Fase 5: imóveis
- Catálogo do GTA 5, interiores, compra e aluguel, estação dentro de casa.

### Fase 6: o resto
- Documentos e radares, namoro, lazer e reboque, cada um como um item separado.

## 9. Riscos e cuidados

- **Atualização do GTA 5 quebra o Script Hook V** (e com ele, nosso mod) até sair uma versão nova. Cuidado: na Steam, use "Só atualizar este jogo quando eu o abrir" e espere a nova versão do Script Hook V antes de jogar.
- **Bug do SHVDN em PCs fora do inglês** (seção 4), por isso a Fase 0.
- **Online:** os mods só no modo história. O `args.txt` desliga o BattlEye.
- **Carros add-on** podem exigir o Gameconfig (aumento de limites) quando forem muitos.
- **Teclas:** o GTA 5 usa muito mais teclas que o SA. As nossas (celular, PC, reboque) precisam ser escolhidas sem conflito e ficar configuráveis.
- **Desempenho:** a interface roda a cada quadro. A lógica pesada fica no relógio (uma vez por minuto de jogo), como no SA.

## 10. Decisões tomadas (7 dez 2026)

1. **Personagem:** os três continuam no jogo, mas o mod é feito para o **Franklin**. A carteira é o dinheiro dele.
2. **Carreira:** **importar a carreira do SA** (save `dev_remoto.json`) para o save do GTA 5. Os carros e imóveis do SA não vêm, porque são de outro mapa: entram como saldo ou ficam de fora (a definir na Fase 1).
3. **Celular:** um **celular nosso com a cara do celular do GTA 5** (aparelho, animação, som e desenho de tela do jogo), com os apps importantes (Banco, Trabalho, Meu Carro…). Isso vem antes de qualquer outro sistema. Detalhes na seção 5.

### Por que não colocar apps dentro do celular do jogo
- Foi a primeira ideia. A biblioteca [iFruit Jailbreak](https://github.com/sruckstar/iFruitJailbreak) registra apps no celular do jogo, mas mexe em endereços internos da memória que **mudam a cada atualização** do GTA 5, e só roda com o ScriptHookVDotNet (que tem o bug #1805).
- O celular próprio com o mesmo desenho dá o mesmo visual sem essas duas dependências, e funciona com qualquer motor (LuaV ou C#).

## 11. Mods de mapa e carros instalados

| Mod | Tipo | Pasta | Linha no `dlclist.xml` | Passo extra no OpenIV |
|---|---|---|---|---|
| Toyota Fortuner (`waldp`) | Carro add-on | `mods\update\x64\dlcpacks\waldp` | `dlcpacks:/waldp/` (feito) | — |
| Honda HR-V 2024 (`hrv2024`) | Carro add-on | `mods\update\x64\dlcpacks\hrv2024` | `dlcpacks:/hrv2024/` | — |
| Venice Beach House (`vbh`) | Casa (mapa) | `mods\update\x64\dlcpacks\vbh` | `dlcpacks:/vbh/` | Substituir 4 `.ymap` dentro de `update.rpf` (veja `D:\MODS GTA 5\_para_o_openiv`) |

## Fontes
- [iFruit Jailbreak (apps, contatos, SMS e e-mails no celular nativo)](https://github.com/sruckstar/iFruitJailbreak)
- [iFruitAddon2 (contatos no celular nativo)](https://github.com/Bob74/iFruitAddon2)
- [Script Hook V (versões suportadas)](https://dev-c.com/gtav/scripthookv/)
- [SHVDN: bug #1805, crash no 3889 com o SHVDN](https://github.com/scripthookvdotnet/scripthookvdotnet/issues/1805)
- [SHVDN: README (versões estáveis incompatíveis a partir do 3258; usar nightly)](https://github.com/scripthookvdotnet/scripthookvdotnet/blob/main/README.md?plain=1)
- [LuaV no GTA5-Mods](https://www.gta5-mods.com/tools/luav) e [código no GitHub](https://github.com/m3nd3zz/LuaV)
- [LemonUI no GTA5-Mods](https://www.gta5-mods.com/tools/lemonui)

## 12. Estado em 7 dez 2026 (atualização)

O celular é PRÓPRIO (F7, estilo iPhone), não o do jogo. Já implementado: Banco, Trabalho, Meu Carro (concessionária, seguro, oficina,
documentos, multas, venda), Casa, E-mail, Vagas, DevShop, Imóveis, Zap e ligações; PC de casa com Expediente (emprego ou freela);
relógio do jogo move a carreira do SA; dinheiro do Franklin = saldo do Ipê Bank. Pendente: teste completo no jogo, vida pessoal
(namoro, necessidades) e eventos de rua (multas por infração).
