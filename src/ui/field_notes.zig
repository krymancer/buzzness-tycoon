//! Copy for the illustrated handbook. Keep each spread to two short lessons
//! and one aside from the newsroom, including on the smallest logical screen.
const book = @import("../handbook.zig");
const tr = @import("../localization.zig").tr;

pub const Entry = struct {
    title: [:0]const u8,
    first: [:0]const u8,
    second: [:0]const u8,
    aside: [:0]const u8,
};

pub fn entry(page: book.Page, pad: bool, available: bool) Entry {
    if (!available) return .{
        .title = tr("A sealed page", "Uma página lacrada"),
        .first = switch (page) {
            .hybrids => tr("Plant or plan your first flower to open the hybrid recipes.", "Plante ou planeje sua primeira flor para abrir as receitas de híbridas."),
            .supers => tr("Research Super Flowers. Follow the lines from Grow Speed and Grid Ring.", "Pesquise Superflores. Siga as linhas de Velocidade de Crescer e Anel da Grade."),
            .visitors => tr("Finish the first contract with 20 deliveries or meet a seasonal visitor.", "Complete o primeiro contrato com 20 entregas ou receba uma visita da estação."),
            .jelly => tr("Unlock Prestige in Research. You will need both Aura Reach and Super Flowers.", "Libere Prestígio na Pesquisa. Você vai precisar de Alcance da Aura e Superflores."),
            else => unreachable,
        },
        .second = tr("Your notes stay in this book across runs, even after New Game.", "Suas anotações ficam no manual entre partidas, até depois de um Novo Jogo."),
        .aside = tr("The seal is real beeswax. We know a supplier.", "O lacre é de cera legítima. Temos contatos."),
    };
    return switch (page) {
        .loop => .{
            .title = tr("From sprout to honey", "Do broto ao mel"),
            .first = tr("Give the sprouts time to open. Bees gather pollen from the blooms and make honey when they get home.", "Espere os brotos se abrirem. As abelhas buscam pólen nas flores e fazem mel ao voltar à colmeia."),
            .second = tr("Use honey to hire workers or buy Instant Grow in Research. It blooms a growing flower automatically.", "Use o mel para contratar operárias ou comprar Crescer Instantâneo na Pesquisa. Ele abre um broto sozinho."),
            .aside = tr("The first jar is always the slowest. We have to lick the spoon.", "O primeiro pote demora. Alguém precisa lamber a colher."),
        },
        .camera => .{
            .title = tr("Finding your way", "De volta pra casa"),
            .first = if (pad) tr("Pan with the right stick, zoom with the triggers. Move the pointer with the left stick. Use the hive button to return.", "Mova a câmera com o analógico direito e use os gatilhos para o zoom. O esquerdo move o cursor. O botão da colmeia centraliza.") else tr("Drag or use WASD to pan. Zoom with the wheel or +/-. Press H or choose the hive button to come home.", "Arraste ou use WASD para mover a câmera. Use a roda ou +/- para o zoom. Pressione H para voltar à colmeia."),
            .second = if (pad) tr("Start opens the menu. Change the HUD with X, open this book with Y. R3 starts a camera tour from the meadow.", "Start abre o menu. X muda a interface e Y abre este manual. No campo, R3 inicia um passeio de câmera.") else tr("U switches between compact and expanded controls. F1 opens the handbook. F6 starts a camera tour.", "U alterna a interface compacta e a expandida. F1 abre o manual. F6 inicia um passeio de câmera."),
            .aside = tr("Nobody is lost. Some of us are on a very long shortcut.", "Ninguém se perdeu. É só um atalho bem comprido."),
        },
        .planting => .{
            .title = tr("Plant or plan?", "Plantar ou planejar?"),
            .first = if (pad) tr("Press X on a tile or pick a brush in Garden. With enough honey, an empty tile gets a sprout right away.", "Aperte X na célula ou escolha um pincel no Jardim. Com mel suficiente, o espaço vazio recebe um broto na hora.") else tr("Click a tile or press G to pick a brush. With enough honey, an empty tile gets a sprout right away.", "Clique numa célula ou use G para escolher um pincel. Com mel suficiente, o espaço vazio recebe um broto na hora."),
            .second = if (pad) tr("On occupied ground, the next flower is planned for free. Hold A to paint, B to stop. An eraser removes only the plan.", "Em solo ocupado, o plano da próxima flor é grátis. Segure A para pintar e B para sair. A borracha só apaga o plano.") else tr("On occupied ground, the next flower is planned for free. Drag to paint, Esc to stop. An eraser removes only the plan.", "Em solo ocupado, o plano da próxima flor é grátis. Arraste para pintar e use Esc para sair. A borracha só apaga o plano."),
            .aside = tr("The tulips have a waiting list. Very exclusive.", "As tulipas têm fila de espera. Chiquérrimas."),
        },
        .wilt => .{
            .title = tr("Brown and bowing", "Curvada e marrom"),
            .first = if (pad) tr("A brown, bent flower is out of pollen. Put the brush away, point at it and press A to clear it for a little honey.", "Uma flor curva e marrom não dá mais pólen. Guarde o pincel, aponte para ela e aperte A para limpar e ganhar mel.") else tr("A brown, bent flower is out of pollen. Put the brush away and click the flower itself to clear it for a little honey.", "Uma flor curva e marrom não dá mais pólen. Guarde o pincel e clique na própria flor para limpar e ganhar mel."),
            .second = tr("Hand clearing keeps your plan. The Removal Brush clears both flower and plan. Gardeners can learn Composting.", "A limpeza à mão mantém o plano. O Pincel de Remoção tira a flor e o plano. Jardineiras aprendem Compostagem."),
            .aside = tr("This flower has retired. Unfortunately, it forgot to leave.", "A flor se aposentou. Só esqueceu de ir embora."),
        },
        .clusters => .{
            .title = tr("Good neighbours", "Boas vizinhas"),
            .first = tr("Connect three or more of one kind along tile edges for 50% more pollen. A rose beside a tulip gives both 25% more.", "Junte três ou mais flores iguais pelas bordas para ganhar 50% de pólen. Rosa ao lado de tulipa dá mais 25% a ambas."),
            .second = tr("Each ring away from the hive adds 4%. Pause over a bloom to check its bonuses and remaining life.", "Cada anel de distância da colmeia soma 4%. Pare o cursor sobre a flor para ver os bônus e a vida restante."),
            .aside = tr("The roses call it networking. The bees call it lunch.", "As rosas chamam de parceria. As abelhas, de almoço."),
        },
        .hybrids => .{
            .title = tr("Hybrid recipes", "Receitas de híbridas"),
            .first = tr("Leave a gap with no plan between a tulip and a rose, in a straight row. Natural growth there gives a pink tulip.", "Deixe um espaço vazio e sem plano entre uma tulipa e uma rosa, em linha reta. Ali pode nascer uma tulipa rosa."),
            .second = tr("Swap the rose for a poppy to grow a red tulip. Both parents must still be alive when the gap fills.", "Troque a rosa por uma papoula para obter uma tulipa vermelha. As duas flores precisam estar vivas quando o espaço se preencher."),
            .aside = tr("Leave room for chemistry. Exactly one tile.", "Dê espaço para a química. Uma célula, pra ser exata."),
        },
        .supers => .{
            .title = tr("One SUPER bloom", "Uma flor SUPER"),
            .first = tr("After researching Super Flowers, complete a 2x2 square of the same living flower to merge the four.", "Após pesquisar Superflores, complete um quadrado 2x2 de flores vivas da mesma espécie para juntar as quatro."),
            .second = tr("The SUPER produces twice the combined pollen of its four flowers. When it wilts, clearing one tile clears the whole block.", "A SUPER rende o dobro do pólen das quatro juntas. Quando murcha, limpar uma célula libera o bloco inteiro."),
            .aside = tr("Four stems, one very large sun hat.", "Quatro hastes e um chapéu de praia tamanho família."),
        },
        .roles => .{
            .title = tr("Meet the crew", "Conheça a equipe"),
            .first = tr("Workers do a bit of everything. Swifts fly twice as fast. Efficient bees gather twice as fast. Gardeners can plant flowers.", "Operárias fazem de tudo. Velozes voam duas vezes mais rápido. Eficientes dobram o ritmo de coleta. Jardineiras plantam flores."),
            .second = if (pad) tr("Unlock roles in Research with Y. Buy with the D-pad. LB/RB changes the quantity in the shop.", "Libere funções na Pesquisa com Y. Compre pelo direcional. LB/RB muda a quantidade na loja.") else tr("Unlock roles in Research with T. Use 1 to 4 for quick hires. Tab changes the quantity in the shop.", "Libere funções na Pesquisa com T. Use 1 a 4 para contratar. Tab muda a quantidade na loja."),
            .aside = tr("Everyone is busy. Even the one who schedules the naps.", "Todas ocupadas. Até a responsável pela escala de sonecas."),
        },
        .profiles => .{
            .title = tr("Tiny biographies", "Pequenas biografias"),
            .first = if (pad) tr("Press L3 in the meadow to meet a bee. LB/RB browses the crew. B returns to the hive.", "Aperte L3 no campo para conhecer uma abelha. LB/RB percorre a equipe. B volta à colmeia.") else tr("Press I in the meadow to meet a bee. Browse with the arrows or the buttons. Esc takes you back.", "Aperte I no campo para conhecer uma abelha. Use as setas ou os botões para trocar. Esc volta ao campo."),
            .second = tr("Quirks are just for fun. Bees start with 60 to 120 seconds of life. Bee Vitality helps the whole crew live longer.", "O jeitinho de cada uma é só por diversão. Elas vivem de 60 a 120 segundos no início. Vitalidade prolonga a vida da equipe."),
            .aside = tr("One of us names every single pollen grain. We are behind.", "Uma de nós dá nome a cada grão de pólen. Estamos atrasadas."),
        },
        .storage => .{
            .title = tr("Room for honey", "Espaço para o mel"),
            .first = tr("The honey bar shows your stock and limit. When full, spend some honey or upgrade Storage to make room for deliveries.", "A barra mostra estoque e limite. Quando encher, gaste mel ou melhore o Armazém para abrir espaço para entregas."),
            .second = tr("If a price exceeds your limit, saving longer will not help. Follow the Storage button in Research to raise the cap.", "Se o preço passa do limite, esperar não resolve. Siga o botão de Armazém na Pesquisa para aumentar a capacidade."),
            .aside = tr("We tried stacking jars sideways. Briefly.", "Tentamos empilhar potes de lado. Por pouco tempo."),
        },
        .exchange => .{
            .title = tr("Honey exchange", "Bolsa de mel"),
            .first = if (pad) tr("View opens the newspaper. Go to Market with RB. A share costs the current price, which changes every 30 seconds.", "View abre o jornal. Vá à Bolsa com RB. Cada ação custa a cotação do momento, que muda a cada 30 segundos.") else tr("Press J and open Market. A share costs the current price, which changes every 30 seconds.", "Aperte J e abra a Bolsa. Cada ação custa a cotação do momento, que muda a cada 30 segundos."),
            .second = tr("Hold up to ten shares. Compare the price with your average cost before selling. Leave room for the entire sale.", "Guarde até dez ações. Compare a cotação ao custo médio antes de vender. Reserve espaço para o valor total da venda."),
            .aside = tr("Our analyst is a bear. He has a personal interest in honey.", "Nosso analista é um urso. Ele tem interesse pessoal no mel."),
        },
        .visitors => .{
            .title = tr("Royal appointments", "Agenda da rainha"),
            .first = tr("Complete 20 deliveries in one season. Claim 10% more honey in Market during the queen's visit, starting at 205 seconds.", "Faça 20 entregas na mesma estação. Peça mais 10% de mel na Bolsa durante a visita da rainha, a partir dos 205 segundos."),
            .second = tr("The beetle arrives at 95 seconds. Save 20% on studio upgrades or trade 25 honey for a 15% boost. Visitor boosts end with the season.", "O besouro chega aos 95 segundos. Poupe 20% no estúdio ou pague 25 de mel por mais 15%. Os bônus de visita duram até o fim da estação."),
            .aside = tr("The queen is punctual. The beetle is fashionably on sale.", "A rainha é pontual. O besouro chega em promoção."),
        },
        .seasons => .{
            .title = tr("Butterfly season", "Época de borboletas"),
            .first = tr("Each season lasts five minutes. Butterflies arrive 15 seconds in and stay for 50 seconds. Watch the newspaper for visitors.", "Cada estação dura cinco minutos. As borboletas chegam aos 15 segundos e ficam por 50. Veja as visitas no jornal."),
            .second = tr("During migration, pollen refills 50% faster on open flowers. Sprouts still grow at their usual speed.", "Na migração, o pólen das flores abertas volta 50% mais rápido. Os brotos seguem no ritmo de sempre."),
            .aside = tr("No passports. Just a lot of very small luggage.", "Sem passaportes. Só um monte de malas minúsculas."),
        },
        .weather => .{
            .title = tr("After the rain", "Depois da chuva"),
            .first = tr("Showers speed up growth and pollen refills by 25%. In winter they look like snow. Watch for a rare flower after the storm.", "A chuva acelera o crescimento e a reposição de pólen em 25%. No inverno, vira neve. Procure uma flor rara depois."),
            .second = if (pad) tr("Find moves the camera. Press A on the glowing flower to collect. A rainbow adds 25% to that reward. Make room first!", "Localizar move a câmera. Aperte A na flor brilhante para colher. O arco-íris dá mais 25% nessa coleta. Reserve espaço!") else tr("Find moves the camera. Click the glowing flower to collect. A rainbow adds 25% to that reward. Make room first!", "Localizar move a câmera. Clique na flor brilhante para colher. O arco-íris dá mais 25% nessa coleta. Reserve espaço!"),
            .aside = tr("The forecast is 100% chance of wet socks.", "Previsão de 100% de chance de meias molhadas."),
        },
        .television => .{
            .title = tr("Bee TV on air", "TV Abelha no ar"),
            .first = tr("Open Today in the newspaper to vote. Choose 50% more honey or double growth and pollen refill speed for 20 seconds.", "Abra Hoje no jornal para votar. Escolha mais 50% de mel ou o dobro de crescimento e reposição de pólen por 20 segundos."),
            .second = tr("Meet the delivery challenge to get both boosts for 20 seconds. Catch up on recent headlines in the archive.", "Vença o desafio de entregas para ganhar os dois bônus por 20 segundos. Reveja as manchetes recentes no arquivo."),
            .aside = tr("Our guests work for pollen. Our microphones are flowers.", "O cachê é em pólen. Os microfones são flores."),
        },
        .research => .{
            .title = tr("Reading the comb", "O mapa dos favos"),
            .first = tr("Follow the arrows to a locked cell. Green means ready, a drop means check honey or storage. Purple marks progress and a star marks the cap.", "Siga as setas até um cadeado. Verde indica compra liberada. Gota pede mel ou espaço. Roxo mostra progresso e estrela marca o limite."),
            .second = if (pad) tr("Y opens Research. Use the D-pad to select, X to buy or follow a requirement. B goes back. RB opens Next up from Tree.", "Y abre a Pesquisa. Selecione com o direcional. X compra ou segue um requisito e B volta. Na Árvore, RB abre Próximas.") else tr("T opens Research. Select with the arrows. Enter buys or follows a requirement. Esc returns. Next up lists unlocked choices.", "T abre a Pesquisa. Use as setas para escolher. Enter compra ou segue um requisito. Esc volta. Próximas lista opções liberadas."),
            .aside = tr("Yes, the research department is six-sided too.", "Sim, o laboratório também tem seis lados."),
        },
        .jelly => .{
            .title = tr("Royal Jelly", "Geleia Real"),
            .first = tr("Prestige opens the Royal Shop. Ascending resets this run's bees, meadow, honey and research for Royal Jelly. Check the preview first.", "Prestígio abre a Loja Real. Ascender reinicia abelhas, campo, mel e pesquisas em troca de Geleia Real. Confira a prévia antes."),
            .second = tr("Each jelly earned adds 10% to the base multiplier, even after spending it. Research Prestige again to shop in the new run.", "Cada geleia recebida soma 10% ao multiplicador base, mesmo depois de gasta. Pesquise Prestígio de novo para voltar à loja."),
            .aside = tr("Keep the crown. Return the tiny office keys.", "Pode ficar com a coroa. Devolva as chavinhas do escritório."),
        },
        .discoveries => .{
            .title = tr("Your collection", "Sua coleção"),
            .first = tr("Discoveries record colony milestones. Check a card to see the goal, and follow lifetime records across runs.", "Descobertas registram os marcos da colmeia. Consulte as metas nos cartões e acompanhe recordes de todas as partidas."),
            .second = tr("New Game replaces the current run and resets prestige. Your discoveries, lifetime records and handbook notes stay.", "Novo Jogo substitui a partida atual e zera o prestígio. Descobertas, recordes históricos e anotações do manual ficam."),
            .aside = tr("We pressed the flowers. The bees preferred portraits.", "Prensamos as flores. As abelhas preferiram retratos."),
        },
    };
}
