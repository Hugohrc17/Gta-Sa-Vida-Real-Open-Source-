# Roadmap: GTA SA Vida Real (cidade viva)

Objetivo: cada canto do mapa com gente e com coisa para fazer, com cara de Brasil e situações da vida normal.
Duas frentes: **mods prontos da comunidade** (visual, trânsito, física, população) e **sistemas nossos** em MoonLoader
(o que dá sentido ao lazer: necessidades, rotina, eventos, atividades).

---

## Fase 0: base técnica estável (antes de tudo)
O jogo hoje tem coisas que brigam entre si e não aguentaria mais peds/carros/mods:

| Situação atual | Problema | Ação |
|---|---|---|
| `cleo/memory512.cs`, `memory1024.cs`, `memory2048.cs` e `MemFix.cs` juntos | 4 scripts mexendo na mesma memória de streaming | trocar tudo por `StreamMemory` do MixSets |
| `III.VC.SA.LimitAdjuster` (fastman92/ThirteenAG) | os mods de população/cidade pedem **Open Limit Adjuster** | trocar por OLA (ajusta limites sozinho) |
| Sem Essentials Pack | CLEO+, framerate fix, correções básicas faltando | instalar o [Essentials](https://www.mixmods.com.br/2019/06/sa-essentials-pack/) por cima (sem sobrescrever o MoonLoader) |
| V HUD já travou em Blueberry | crash conhecido | segue desligado |

Também: backup da pasta do jogo e do save antes de cada fase; lista de IDs/modelos ocupados (carros substituídos,
skins usadas no Tinder, objetos 19901+) para nenhum mod pisar no outro.

## Fase 1: cara brasileira (mods prontos)
- [Ruas Brasileiras v2.0](https://www.mixmods.com.br/2017/12/ruas-brasileiras-mixmods-v2-0/) + [sinalização horizontal v2](https://www.gtainside.com/en/sanandreas/mods/162319-ruas-brasileiras-com-sinaliza-o-horizontal-v2-gta-brasil/) (LS, SF, LV, estradas)
- [Placas de trânsito brasileiras](https://www.gtainside.com/en/sanandreas/maps/160020-mod-sinaliza-es-e-placas-de-tr-nsito-brasileiro/) (pede OLA)
- Lombadas Brasileiras (categoria [Mods Brasileiros](https://www.mixmods.com.br/gta-sa/mods-brasileiros/))
- **Semáforo brasileiro: não existe mod só disso.** Fazemos nós: trocar o modelo do semáforo (mesmo pipeline Blender + DragonFF dos notebooks).
- Alternativa grande: [TC GTA Brasil](https://github.com/pulse-club/gta-brasil) (Lite). Muda peds, carros e lojas inteiras: bonito, mas conflita com nossos carros/skins. Melhor usar **peças** dele.

## Fase 2: trânsito, física e população (mods prontos + ajuste nosso)
- [Real Traffic Fix v2.2.1](https://www.mixmods.com.br/2022/04/real-traffic-fix/) (Junior_Djjr): IA do trânsito, caminhão na direita, frenagem, lombadas. Tem `Ext_TogglePlayerAutoDrive` para scripts.
- [Ragdoll Bullet Physics + Fix](https://www.mixmods.com.br/2021/09/mod-ragdoll-bullet-physics-fix-fisica-realista/) (madleg, com fixes do Junior_Djjr). O Jolt Ragdoll (Patreon) exige MoonLoader 0.27: incompatível com o nosso 0.26.5 por enquanto.
- [Busy Pedestrians: Peds Events Project](https://libertycity.net/files/gta-san-andreas/199982-busy-pedestrians-peds-events-project.html): carteiros, garis, músicos de rua, peds usando máquinas, eventos com motoristas. Pede Essentials + OLA.
- [PedFuncs](https://www.mixmods.com.br/2022/07/pedfuncs/): variação de roupa/textura (menos clones).
- **`popcycle.dat` nosso**: densidade por zona e horário (praia lotada de dia e no fim de semana, centro cheio no rush,
  bairros vazios de madrugada). É aqui que entra "mais gente na praia".

## Fase 3: sistemas nossos (o coração do projeto)

### 3.1 Necessidades e humor (o motor do lazer)
Sem motivo, lazer vira enfeite. Barras: **fome, sono, higiene, diversão, social** → **humor**.
Humor mexe em: desempenho no trabalho, chance no Tinder/namoro, tarefas, saúde. Comer, dormir em casa, tomar banho,
sair com amigos e lazer recuperam cada barra.

### 3.2 Motor de Atividades (dados, não código)
Um catálogo de atividades por lugar: `{ zona, coordenadas, dias, horários, custo, efeitos, cena }`. A cena cria peds e
objetos só perto do jogador (raio ~100 m) e some ao sair. App **Rolê** no celular: "o que tem perto agora".

### 3.3 Lazer (primeiros pacotes)
- **Praia** (Santa Maria/Verona): guarda-sol e cadeira de aluguel, ambulante de mate/açaí/milho/picolé, vôlei e
  futevôlei, banho de mar, pôr do sol. Lotada sábado/domingo.
- **Boteco**: sinuca, futebol na TV, petisco; amigos aparecem.
- **Pelada** no campo de terra/society, **academia** ao ar livre, **corrida** na orla, **pesca** no píer.
- **Balada/show** (Alhambra, clubes de SF/LV), **cinema**, **parque**, **cassino** (LV).
- **Churrasco em casa** com amigos, família ou namorada.
- **Viagens** LS ↔ SF ↔ LV de ônibus ou avião (fim de semana fora).

### 3.4 Vida normal
- **Mercado e geladeira**: compras do mês, comida em casa (liga com fome).
- **Contas da casa**: luz, água, internet, condomínio; corte se atrasar.
- **Carro**: IPVA/licenciamento, revisão, pneu furado, lava-jato, estacionamento, flanelinha, Zona Azul, **blitz**
  (Lei Seca, documentos: já temos CNH/multas).
- **Trânsito**: horário de pico com engarrafamento, chuva que alaga rua.
- **Imprevistos**: celular roubado (seguro), assalto, doença (SUS x plano de saúde).
- **Transporte**: ônibus com pontos, moto-táxi, Uber (também como bico).

### 3.5 Gente de verdade
Ambulantes e camelôs, motoboy de delivery, feira livre de fim de semana, igreja no domingo, vizinhos, **amigos** (além
do namoro, com convites), mãe visitando, aniversários. Namoro fases 2-5 (presentes, ciúme, casamento, esposa morando junto).

### 3.6 Calendário brasileiro
Carnaval (blocos na rua), Festa Junina (quadrilha, quentão), Copa do Mundo (rua pintada, jogo no bar), Natal,
Réveillon na praia com fogos, 13º em dezembro, feriados prolongados (estrada cheia).

---

## Ordem sugerida
1. Fase 0 (base) → 2. Fase 2 (trânsito + ragdoll + popcycle) → 3. Fase 1 (Brasil) → 4. Necessidades + motor de
atividades + praia → 5. Vida normal → 6. Calendário e eventos → 7. Gente/amigos e namoro fases 2-5.
Cada fase: instalar/criar, testar no jogo, commit.

## Riscos
- Limites do jogo (pool de 140 peds, streaming): OLA + cenas só perto do jogador.
- Conflitos de ID/modelo entre mods: manter `docs/ids_ocupados.md`.
- Mods grandes (Busy Pedestrians tem 159 MB, TC GTA Brasil) aumentam a chance de crash: instalar um por vez.
