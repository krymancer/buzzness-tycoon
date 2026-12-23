//! Copy for the illustrated handbook. Keep each spread to two short lessons
//! and one aside from the newsroom, including on the smallest logical screen.
const book = @import("../handbook.zig");
const tr = @import("../localization.zig").tr;
const patterns = @import("../patterns.zig");
const plant_menu = @import("plant_menu.zig");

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
            .title = tr("Paint your garden", "Pinte seu jardim"),
            .first = if (pad) tr("X opens the paint tray. LB/RB picks a flower. Hold A and move to plant for honey. B puts the brush away.", "X abre a bandeja de pincéis. LB/RB escolhe a flor. Segure A e mova para plantar com mel. B guarda o pincel.") else tr("Click an empty tile or press G for the paint tray. Pick a flower, then click or drag to plant for honey. Esc puts it away.", "Clique numa célula vazia ou aperte G para abrir a bandeja. Escolha a flor e clique ou arraste para plantar com mel. Esc guarda."),
            .second = tr("Paint over a living flower to plan the next one for free. Short on honey? Empty soil waits for a free sprout too.", "Pinte sobre uma flor viva para planejar a próxima de graça. Faltou mel? O solo vazio também espera um broto grátis."),
            .aside = tr("The tulips have a waiting list. Very exclusive.", "As tulipas têm fila de espera. Chiquérrimas."),
        },
        .wilt => .{
            .title = tr("Brown and bowing", "Curvada e marrom"),
            .first = if (pad) tr("A brown, bent flower is out of pollen. Point at it and press A for a little honey. Quick presses clear a whole patch.", "Uma flor curva e marrom não dá mais pólen. Aponte e aperte A para ganhar um pouco de mel. Aperte rápido para limpar várias.") else tr("A brown, bent flower is out of pollen. Click it for a little honey. Click fast to clear a whole patch.", "Uma flor curva e marrom não dá mais pólen. Clique nela para ganhar um pouco de mel. Clique rápido para limpar várias."),
            .second = tr("Brushes clear withered flowers too, then plant the next. The Eraser in Research digs up living ones. Gardeners can learn Composting.", "Os pincéis também limpam as murchas e já plantam a próxima. A Borracha, na Pesquisa, tira as vivas. Jardineiras aprendem Compostagem."),
            .aside = tr("This flower has retired. Unfortunately, it forgot to leave.", "A flor se aposentou. Só esqueceu de ir embora."),
        },
        .clusters => .{
            .title = tr("Good neighbours", "Boas vizinhas"),
            .first = tr("Connect three or more of one kind along tile edges for 50% more pollen. A rose beside a tulip gives both 25% more.", "Junte três ou mais flores iguais pelas bordas para ganhar 50% de pólen. Rosa ao lado de tulipa dá mais 25% a ambas."),
            .second = tr("Each ring away from the hive adds 4%. Pause over a bloom to check its bonuses and remaining life.", "Cada anel de distância da colmeia soma 4%. Pare o cursor sobre a flor para ver os bônus e a vida restante."),
            .aside = tr("The roses call it networking. The bees call it lunch.", "As rosas chamam de parceria. As abelhas, de almoço."),
        },
        .hybrids => .{
            .title = tr("Flowers from patterns", "Flores de padrões"),
            .first = tr("You start with roses and tulips. Paint them in the right pattern and leave the gaps empty. Something new can grow there.", "Você começa com rosas e tulipas. Pinte o padrão certo e deixe os espaços vazios. Ali pode nascer uma flor nova."),
            .second = tr("Sparkles mean the pattern works. Wild flowers only count once you paint over them, which is free. Any direction is fine.", "Brilhos mostram que o padrão funciona. Flores silvestres só contam depois de pintadas, o que é grátis. Vale em qualquer direção."),
            .aside = tr("The next pages have hints. We are open to bribes, in honey.", "As próximas páginas têm dicas. Aceitamos suborno em mel."),
        },
        .dandelion, .pink_tulip, .poppy, .red_tulip, .hyacinth, .iris => pattern(page),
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
            .first = tr("Votes and rare flowers show up at the top of the screen. A vote gives 50% more honey or double growth and pollen refill for 20 seconds.", "Votações e flores raras aparecem no alto da tela. Um voto dá mais 50% de mel ou o dobro de crescimento e pólen por 20 segundos."),
            .second = if (pad) tr("Win the delivery challenge to get both. Everything else is in the newspaper. Press View to read it.", "Vença o desafio de entregas para ganhar os dois. O resto está no jornal. Aperte View para ler.") else tr("Win the delivery challenge to get both. Everything else is in the newspaper. Press J to read it.", "Vença o desafio de entregas para ganhar os dois. O resto está no jornal. Aperte J para ler."),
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

/// Words beside the pattern board. The board itself says where things go.
fn pattern(page: book.Page) Entry {
    const flower = page.flower().?;
    const known = patterns.isKnown(flower);
    return .{
        .title = if (known) plant_menu.flowerName(flower) else "???",
        .first = if (known)
            tr("Found! Pick it in the paint tray. The pattern still grows it for free.", "Achada! Escolha na bandeja de pincéis. O padrão ainda faz nascer de graça.")
        else switch (patterns.hints[@intFromEnum(flower)]) {
            0 => tr("Nobody has seen this one yet. The first hint names the flowers it needs.", "Ninguém viu esta ainda. A primeira dica diz de quais flores ela precisa."),
            1 => tr("Those are its parents. The next hint fills in half of the pattern.", "Essas são as flores do padrão. A próxima dica mostra metade dele."),
            2 => tr("Keep the sparkling tiles empty. The last hint shows the rest.", "Deixe as células com brilho vazias. A última dica mostra o resto."),
            else => tr("Paint this, keep the sparkling tiles empty and give it a moment.", "Pinte assim, deixe as células com brilho vazias e espere um pouco."),
        },
        .second = "",
        .aside = switch (flower) {
            .pink_tulip => tr("The rose and the tulip deny everything.", "A rosa e a tulipa negam tudo."),
            .poppy => tr("It arrived in a hurry and will leave in one too.", "Chegou com pressa e vai embora com pressa."),
            .red_tulip => tr("Takes its time. Says it is worth it. It is.", "Demora. Diz que vale a pena. E vale."),
            .hyacinth => tr("Our gardener drew this one on a napkin. Twice.", "Nossa jardineira desenhou esta num guardanapo. Duas vezes."),
            .iris => tr("Best admired from above. We checked.", "Mais bonita vista de cima. Nós conferimos."),
            else => tr("Two roses, a gust of wind and a lot of gossip.", "Duas rosas, um ventinho e muita fofoca."),
        },
    };
}
