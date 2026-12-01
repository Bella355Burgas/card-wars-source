extends RefCounted
## The rules of the «Правила» window (main.show_rules), in Russian and in English, by sections.
## Taken from the official rulebooks (Ultimate Collection 2024, Doubles Tournament Deluxe,
## Flame Princess vs. Fern) and checked against the engine (scripts/core/game.gd); the rules of
## our own modes (на троих, by network) are ours. Words are the cards' words: ФЛЮП, жетон мороза,
## жетон огня, жетон атаки, Хрум, Бух, командная карта.
## A section: [title, bbcode]. H marks a heading inside a section, A a word to notice.

const H := "[b][color=#a3501c]%s[/color][/b]"
const A := "[color=#2a6585]%s[/color]"


## The sections in a language ("ru" or "en"); `touch`: the controls of a phone.
static func sections(lang: String, touch: bool) -> Array:
	var out: Array = (EN if lang == "en" else RU).duplicate()
	var controls: String
	if lang == "en":
		controls = EN_TOUCH if touch else EN_PC
	else:
		controls = RU_TOUCH if touch else RU_PC
	out.insert(CONTROLS_AT, ["Controls" if lang == "en" else "Управление", controls])
	return out.map(func(s): return [s[0], _marks(s[1])])


## «#H text#» and «#A text#» in the texts below become the colors of H and A.
static func _marks(text: String) -> String:
	var re := RegEx.create_from_string("#([HA]) (.+?)#")
	var out := ""
	var at := 0
	for m in re.search_all(text):
		out += text.substr(at, m.get_start() - at)
		out += (H if m.get_string(1) == "H" else A) % m.get_string(2)
		at = m.get_end()
	return out + text.substr(at)


## Where «Управление» goes among the sections.
const CONTROLS_AT := 8


# ================================================================ Русский

const RU := [
["Подготовка", """#H Цель#
У каждого игрока 25 жизней. Больше 25 жизней быть не может. Сведи жизни соперника с 25 до 0, и ты победил.

#H Подготовка#
1. Каждый выбирает колоду и героя. В готовой колоде 40 карт и 4 земли. Карту героя можно взять к любой колоде.
2. Земли кладутся в ряд. Земли соперника лежат напротив твоих, так получается поле из 4 зон.
3. Первого игрока выбирает монетка.
4. Колоды перемешиваются, каждый берёт 5 карт.
5. Один раз за игру, в самом начале, можно сменить стартовую руку: 5 карт уходят в колоду, она перемешивается, и ты берёшь 5 новых.

#H Земли#
Синяя равнина, Кукурузное поле, Добрая земля, Бесполезное болото, Песчаная земля, Ледяная земля и Лавовая равнина. Если у колоды земли двух типов, ты сам расставляешь их перед игрой.

#H Карта#
В кружке слева вверху #A стоимость#. Справа вверху тип земли карты. Внизу #A атака# и #A защита# существа. Посередине текст способности."""],

["Ход", """Шаги 3, 4 и 5 можно делать в любом порядке.

1. #A Подготовка.# Все твои повёрнутые существа и строения встают прямо. Затем срабатывает всё, что действует «в начале хода». Если таких эффектов несколько, порядок выбираешь ты.
2. #A Добор.# Возьми 1 карту. Первый игрок тоже берёт карту в свой первый ход. Руку до 5 карт не добирают: она растёт и уменьшается по ходу игры.
3. #A Действия.# Каждый ход у тебя 2 действия. Ими разыгрывают карты и оплачивают способности. Тратить все не обязательно.
4. #A ФЛЮП.# По желанию поверни существо или строение, чтобы применить его способность ФЛЮП.
5. #A Добор за действие.# За 1 действие можно взять ещё 1 карту. Если действия остались, взятую карту можно сразу сыграть. Неистраченные действия в конце хода пропадают.
6. #A Атака.# Все твои неповёрнутые существа обязаны атаковать. Порядок выбираешь ты.
7. #A Конец хода.# Срабатывает всё, что действует «в конце хода», и ходит соперник.

#H Первый ход#
Первый игрок в свой первый ход не может применять ФЛЮП и атаковать.

#H Карты кончились#
Предела руки нет. Если колода кончилась, ты не проигрываешь: просто не берёшь карту."""],

["Розыгрыш", """#H Стоимость#
Число в кружке значит две вещи: сколько действий нужно потратить и сколько земель этого типа ты должен контролировать. Существо за 2 с Кукурузного поля требует 2 действия и 2 твоих Кукурузных поля, лицом вверх.

#H Существа#
Существо можно поставить на любую свою землю в любой зоне, тип земли не важен. Оно входит в игру готовым и стоит там, пока его не победят, не переместят или ты его не заменишь.
Чтобы поставить существо туда, где уже стоит твоё, старое нужно заменить: оно уходит в сброс владельца, жетоны с него снимаются. Повёрнутое существо заменить нельзя. Нельзя заменить и существо на замороженной земле.

#H Строения#
Строение кладётся под любую свою землю, есть там существо или нет. Строения нельзя атаковать, урон они обычно не получают, но их можно уничтожить. Своё строение можно заменить новым в той же зоне.

#H Заклинания#
Заклинание срабатывает и сразу уходит в сброс. На стол оно не кладётся.

#H Радужные карты#
Радужной карте подходит любая земля лицом вверх, в любом сочетании. Своего типа у радужной карты нет.

#H Карты за 0#
Карта за 0 не требует действий. Её можно сыграть даже после двух потраченных действий, но только в свой ход. Карте за 0 с типом земли нужна хотя бы 1 твоя земля этого типа лицом вверх. Радужную карту за 0 можно сыграть, даже если все твои земли перевёрнуты.

#H Бесплатно#
«Бесплатно» значит за 0 действий. Земли нужного типа всё равно нужны."""],

["Бой", """Атакующее существо поворачивается и смотрит на свою зону у соперника.

#H Зона пуста#
Если напротив нет существа, урон в размере атаки получает сам соперник.

#H Напротив существо#
Если напротив стоит существо, оба наносят урон одновременно: атакующий наносит свою атаку защитнику, защитник свою атаку атакующему. Повёрнутое после ФЛЮП существо всё равно защищает свою зону.

#H Урон#
Урон на существе остаётся между ходами. Когда урон становится равен защите или больше, существо уничтожено и уходит в сброс владельца.

Ход кончается, когда все твои готовые существа повернулись и закончили атаку."""],

["ФЛЮП", """#H ФЛЮП#
Чтобы применить ФЛЮП, поверни существо или строение и сделай то, что написано на карте. Оно останется повёрнутым до начала твоего следующего хода.
• ФЛЮП можно применить до действий, между ними или после, но до атаки.
• Можно в тот же ход, когда карта вошла в игру.
• Только в свой ход.
• Существо после ФЛЮП не атакует, но защищает свою зону.
• ФЛЮП всегда по желанию: не хочешь, и существо атакует.

#H Другие способности#
Большинство способностей действуют всегда, пока карта в игре. То, что написано до знака #A >>>#, это цена способности. Нельзя применить способность, если не можешь заплатить, а платить или нет, решаешь ты. Такие способности можно применять сколько угодно раз за свой ход, если на карте не сказано иначе.
Если способность стоит действие, тип земли для неё не нужен.
«В этой зоне» значит в зоне, где лежит сама карта.

#H Выбранная цель#
Если в тексте карты есть «выбранный», нужна подходящая цель. Если цели нет, заклинание или способность применить нельзя. Если цель есть, выбрать её обязательно, даже если это твоя карта. Карту без цели можно сыграть всегда, даже если её эффект ничего не сделает.

#H Герои#
Свойство героя действует всегда, когда выполнено условие, даже в ход соперника. Свойства с ценой применяются в свой ход сколько угодно раз, если не сказано иначе. «Раз за ход» и «раз за игру» тоже только в свой ход."""],

["Жетоны", """#H Мороз#
Некоторые карты замораживают земли: на землю кладётся #A жетон мороза#. Замороженная земля сохраняет свой тип.
• На замороженную землю нельзя ставить существ.
• Существо, которое уже там стояло, остаётся.
• Существо на замороженной земле нельзя заменить, но эффектом его можно переместить туда или оттуда.
• На земле не бывает больше одного жетона. Замороженную землю можно заморозить снова: эффекты разморозки и заморозки сработают ещё раз.
• Чтобы снять мороз со своей земли, сбрось карту с руки в свой ход. Одна карта снимает один жетон.
• Перевёрнутая земля сохраняет жетон, и её тоже можно заморозить.

#H Огонь#
#A Поджечь# значит положить жетон огня на существо или игрока. Он сразу получает 1 урон. В начале хода своего владельца горящее существо или горящий игрок получает 1 урон за каждый свой жетон огня. Жетонов огня на одной цели может быть сколько угодно. Когда существо уходит из игры, жетоны с него снимаются.

#H Атака#
Каждый #A жетон атаки# даёт существу +1 к атаке всегда, а не только в бою. Когда существо уходит из игры, жетоны с него снимаются.

#H Хрум#
Когда существо с #A Хрум# заменяют, оно не уходит в сброс, а ложится под новое существо. Новое существо прибавляет к себе его атаку и защиту и забирает все его жетоны, и урон тоже. Текст карты при этом не переходит. Существа в такой стопке считаются одной картой. Существо с Хрум можно заменить другим существом с Хрум, тогда стопка растёт. Когда верхнее существо уходит из игры, вся стопка уходит с ним.

#H Бух#
Когда играешь существо с #A Бух#, его стоимость уменьшается на стоимость существа, которое оно заменяет. Если и так не хватает, сыграть его нельзя. После розыгрыша стоимость снова обычная."""],

["Словарь", """#A Соседний.# Существо в зоне сразу слева или справа от другого. Твои карты соседствуют только с твоими. Строение не соседствует с существом своей же зоны.
#A Перемещение.# Существо или строение меняет зону, только если это разрешает карта. Нельзя переместить существо в зону, где уже стоит твоё существо, и строение туда, где уже есть твоё строение.
#A Уничтожить.# Карта уходит в сброс своего владельца.
#A Сбросить.# Карта уходит с руки в сброс. Какую, выбираешь ты, если не сказано иначе.
#A Сброс.# Лежит лицом вверх, оба игрока могут его смотреть. Если ты взял под контроль карту соперника и её уничтожили, она уходит в сброс соперника.
#A Пустая.# Земля, на которой нет твоего существа. Существо, атакующее пустую землю, бьёт соперника.
#A Перевёрнутая земля.# Не считается ни за какой тип. На неё можно ставить существ, под неё можно класть строения, существа на ней играют как обычно.
#A Контролировать и владеть.# Карты из твоей колоды твои. Существа и строения на твоей стороне под твоим контролем. Заклинания никто не контролирует.
#A Заменить.# Только когда в игру входит новое существо или строение. Заменённая карта сбрасывается, а не уничтожается.
#A Восстановить.# Вернуть жизни игроку, не больше 25, или снять урон с существа. Если жизни полные или урона нет, ничего не происходит.
#A Противник.# Другой игрок, а не его существа.
#A Дружественный.# Твоё или твоего напарника.
#A Командная карта.# Карта игры 2 на 2."""],

["Своя колода", """#H Как собрать#
1. Земли: ровно 4, любых типов. Чтобы сыграть карту за 2, нужны 2 земли её типа лицом вверх.
2. Карты: не меньше 40, больше можно. Не больше 3 копий одной карты.
3. Герой: любой, с землями он не связан.
Карта за 0 с типом земли попадает в колоду, только если в колоде есть земля её типа.

Колоды собираются в «Конструкторе колод». Колоду, которая нарушает правила, можно сохранить черновиком."""],

["2 на 2", """#H Команды#
Две команды по два игрока. Напарники сидят друг напротив друга, ходы идут по кругу. У команды общие 40 жизней. Сведи жизни команды соперников с 40 до 0.

#H Поле#
Две твои земли смотрят на соперника слева, две на соперника справа. Получается 8 зон. Твои средние земли считаются соседними.

#H Первый круг#
Первые три игрока в свой первый ход не применяют ФЛЮП и не атакуют. Четвёртый уже может.

#H Противник#
Если в карте сказано «противник», это любой из двух соперников: когда это важно, выбираешь ты. «Каждое существо противника» значит существа обоих. Неважно, кого из соперников ты бьёшь: жизни у них общие.

#H Командные карты#
Командную карту кладёшь перед собой. Ей могут пользоваться и ты, и напарник. У каждого игрока одна командная карта в игре: новая заменяет старую, старая уходит в сброс. Играется только в свой ход за действия в кружке.

#H Пустые места#
Свободные места занимает ИИ. По сети он играет на ПК создателя комнаты."""],

["На троих", """Каждый сам за себя, у каждого 25 жизней, ходы идут по кругу.

#H Поле#
Две твои земли смотрят на соперника слева, две на соперника справа.

#H Первый круг#
Первые два игрока в свой первый ход не применяют ФЛЮП и не атакуют.

#H Противник#
«Противник» в тексте карты значит любой из двух соперников: когда это важно, выбираешь ты. «Каждое существо противника» значит существа обоих.

#H Выбывание#
Кто первым теряет все жизни, выбывает. Его карты уходят со стола, а двое оставшихся доигрывают 1 на 1, пары зон остаются прежними. Выбывший смотрит партию до конца. Побеждает последний."""],

["Как играть", """#H На одном устройстве#
Двое играют за одним устройством. Между ходами экран закрывает шторка, чтобы соперник не видел твою руку. Если соперник выбирает карту из своей руки в твой ход, на экране будут его карты: отвернись.

#H По сети#
«Играть» → «По сети». Создай комнату и отправь другу код, или войди по коду друга. Ещё есть быстрая игра, рейтинг и игра по IP. У обоих должна быть одна версия игры. Если связь пропала, партия встаёт на паузу и продолжается с того же места, когда игрок вернётся.

#H С ИИ#
ИИ играет по тем же правилам. Его силу выбираешь, когда выбираешь героев."""],
]


const RU_PC := """#H Мышь и клавиши#
• Перетащи карту из руки в зону, или нажми на карту, а потом на подсвеченную зону.
• Нажми на своё существо или строение: откроется меню с ФЛЮП, способностями и атакой.
• Нажми на свою колоду, чтобы взять карту за действие.
• Нажми на замороженную свою землю, чтобы снять мороз сбросом карты.
• Правая кнопка мыши: рассмотреть любую открытую карту.
• Пробел: ускорить анимации.
• F11: полный экран.
• Esc: меню."""


const RU_TOUCH := """#H Касания#
• Перетащи карту из руки в зону, или коснись карты, а потом подсвеченной зоны.
• Коснись своего существа или строения: откроется меню с ФЛЮП, способностями и атакой.
• Коснись своей колоды, чтобы взять карту за действие.
• Коснись замороженной своей земли, чтобы снять мороз сбросом карты.
• Подержи палец на открытой карте, чтобы рассмотреть её.
• Кнопка «Назад»: меню."""


# ================================================================ English

const EN := [
["Setup", """#H Goal#
Each player starts with 25 hit points. That is also the most you can have. Bring your opponent from 25 to 0 and you are the Cool Guy.

#H Setup#
1. Each player picks a deck and a hero. A ready deck is 40 cards and 4 Landscapes. Any hero card can go with any deck.
2. Lay your Landscapes in a row. Your opponent's lie opposite yours, which makes a field of 4 Lanes.
3. A coin decides who goes first.
4. Shuffle the decks and draw 5 cards each.
5. Once per game, at the very start, you may take a mulligan: put your 5 cards back, shuffle and draw 5 new ones.

#H Landscapes#
Blue Plains, Cornfield, NiceLands, Useless Swamp, SandyLands, IcyLands and LavaFlats. If a deck has two Landscape types, you arrange them before the game.

#H A card#
The circle at the top left is the #A cost#. The top right shows the card's Landscape type. At the bottom are a Creature's #A attack# and #A defense#. The game text is in the middle."""],

["Turn", """Steps 3, 4 and 5 can be done in any order.

1. #A Ready.# All your exhausted Creatures and Buildings stand up. Then every "at the start of your turn" effect happens. If there are several, you choose the order.
2. #A Draw.# Draw 1 card, even as the very first player. You do not refill your hand: it grows and shrinks as the game goes on.
3. #A Actions.# You get 2 actions each turn. Use them to play cards and pay for abilities. You do not have to spend them all.
4. #A FLOOP.# If you like, exhaust a Creature or Building to use its FLOOP ability.
5. #A Draw for an action.# Pay 1 action to draw 1 more card. If you still have actions, you may play it right away. Unspent actions are lost at the end of the turn.
6. #A Fight.# All your ready Creatures must Fight. You choose the order.
7. #A End of turn.# Every "at the end of turn" effect happens, then your opponent's turn begins.

#H First turn#
The first player cannot FLOOP or Fight on their first turn.

#H Out of cards#
There is no hand size limit. If your deck runs out you do not lose: you just do not draw."""],

["Playing", """#H Cost#
The number in the circle means two things: how many actions you spend and how many Landscapes of that type you must control. A Cornfield Creature costing 2 needs 2 actions and 2 face-up Cornfields of yours.

#H Creatures#
A Creature can go on any of your Landscapes in any Lane, whatever its type. It enters play ready and stays until it is destroyed, moved, or you replace it.
To play a Creature where you already have one, you must replace the old one: it goes to its owner's discard pile and its tokens are removed. You cannot replace a Flooped Creature, nor a Creature on a frozen Landscape.

#H Buildings#
A Building goes below any of your Landscapes, with or without a Creature on it. Buildings cannot be attacked and do not normally take damage, but they can be destroyed. You can replace your Building with a new one in the same Lane.

#H Spells#
A Spell happens and then goes to the discard pile. It never lies on the table.

#H Rainbow cards#
Any face-up Landscape works for a Rainbow card, in any mix. A Rainbow card has no Landscape type of its own.

#H Cost 0 cards#
A cost 0 card needs no actions. You may play it even after both actions are spent, but only on your turn. A cost 0 card with a Landscape type still needs at least 1 face-up Landscape of that type. A Rainbow cost 0 card can be played even if all your Landscapes are face down.

#H Free#
"Free" means 0 actions. You still need the Landscapes of its type."""],

["Fighting", """A Creature that Fights is exhausted and looks at its Lane on the opponent's side.

#H Empty Lane#
If there is no Creature opposite, the opponent loses hit points equal to the attacker's ATK.

#H A Creature opposite#
If there is a Creature opposite, both deal damage at the same time: the attacker deals its ATK to the defender, the defender its ATK to the attacker. A Flooped Creature still defends its Lane.

#H Damage#
Damage on a Creature stays between turns. When the damage equals its DEF or more, the Creature is destroyed and goes to its owner's discard pile.

Your turn ends once all your ready Creatures are exhausted and done Fighting."""],

["FLOOP", """#H FLOOP#
To FLOOP, exhaust a Creature or Building and do what the card says. It stays exhausted until the start of your next turn.
• You may FLOOP before your actions, between them or after them, but before you Fight.
• You may FLOOP a card on the turn it enters play.
• Only on your own turn.
• A Flooped Creature does not Fight, but it still defends its Lane.
• FLOOP is always optional: skip it and the Creature Fights instead.

#H Other abilities#
Most abilities are always on while the card is in play. Anything before #A >>># is the cost of the ability. You cannot use it if you cannot pay, and paying is always your choice. You may use such abilities any number of times on your turn unless the card says otherwise.
An ability that costs an action does not need any Landscape type.
"In this Lane" means the Lane the card occupies.

#H Targets#
If a card says "target", it needs a legal target. With no legal target you cannot use the Spell or ability. If there is one, you must pick it, even your own card. A card with no target can always be played, even if it does nothing.

#H Heroes#
A hero's ability works whenever its condition is met, even on your opponent's turn. Abilities with a cost are used on your turn, any number of times unless stated otherwise. "Once per turn" and "once per game" also happen on your turn."""],

["Tokens", """#H Frozen#
Some cards freeze Landscapes: a #A frozen token# goes on the tile. A frozen Landscape keeps its type.
• You cannot play a Creature onto a frozen Landscape.
• A Creature already there stays.
• A Creature on a frozen Landscape cannot be replaced, but an effect can move it onto or off of one.
• A Landscape never has more than 1 token. A frozen Landscape can be frozen again: thaw and freeze effects happen once more.
• To remove a frozen token from your Landscape, discard a card from your hand on your turn. One card removes one token.
• A face-down Landscape keeps its token and can be frozen too.

#H Burn#
To #A burn# a Creature or a player, put a burn token on it. It takes 1 damage at once. At the start of its controller's turn a burning Creature or player takes 1 damage for each burn token on it. There is no limit to burn tokens on one target. When a Creature leaves play, its tokens are removed.

#H Attack#
Each #A attack token# gives a Creature +1 ATK at all times, not only when it Fights. When a Creature leaves play, its tokens are removed.

#H Gobble#
When a Creature with #A Gobble# is replaced, it does not go to the discard pile: it goes under the new Creature. The new Creature adds its ATK and DEF and takes all its tokens, damage too. The game text does not move over. Creatures in such a stack count as one card. A Gobble Creature can be replaced by another Gobble Creature, and the stack grows. When the top Creature leaves play, the whole stack goes with it.

#H Whump#
When you play a Creature with #A Whump#, its cost is lowered by the cost of the Creature it replaces. If you still cannot pay, you cannot play it. Once played, its cost is back to normal."""],

["Glossary", """#A Adjacent.# A Creature in the Lane right to the left or right of another. Your cards are only adjacent to your own. A Building is not adjacent to the Creature in its own Lane.
#A Moving.# A Creature or Building changes Lanes only when a card says so. You may not move a Creature into a Lane where you already have one, nor a Building where you already have a Building.
#A Destroy.# The card goes to its owner's discard pile.
#A Discard.# A card goes from your hand to your discard pile. You choose which unless stated otherwise.
#A Discard pile.# Face up, both players may look at it. If you control your opponent's card when it is destroyed, it goes to their discard pile.
#A Empty.# A Landscape with no Creature of yours on it. A Creature that attacks an empty Landscape hits the opponent.
#A Face-down Landscape.# It counts as no type. You may still play Creatures onto it and Buildings below it, and Creatures on it play as usual.
#A Own and control.# Cards from your deck are yours. Creatures and Buildings on your side are under your control. Nobody controls a Spell.
#A Replace.# Only when a new Creature or Building enters play. Replacing is a discard, not a destroy.
#A Heal.# Give hit points back to a player, never above 25, or remove damage from a Creature. With full hit points or no damage nothing happens.
#A Opponent.# The other player, not their Creatures.
#A Friendly.# Yours or your teammate's.
#A Teamwork card.# A card of the Doubles game."""],

["Own deck", """#H How to build#
1. Landscapes: exactly 4, of any types. To play a card that costs 2, you need 2 face-up Landscapes of its type.
2. Cards: at least 40, more is fine. No more than 3 copies of one card.
3. Hero: any, heroes are not tied to Landscapes.
A cost 0 card with a Landscape type can go in only if the deck has a Landscape of its type.

Decks are built in the Deck Builder. A deck that breaks the rules can be saved as a draft."""],

["Doubles", """#H Teams#
Two teams of two. Teammates sit across from each other, turns go around the table. A team shares 40 hit points. Bring the other team from 40 to 0.

#H The field#
Two of your Landscapes face the opponent on your left, two the opponent on your right. That makes 8 Lanes. Your middle two Landscapes count as adjacent.

#H First round#
The first three players cannot FLOOP or Fight on their first turn. The fourth one can.

#H Opponent#
When a card says "opponent", it is either of the two: if it matters, you choose. "Each opposing Creature" means the Creatures of both. It does not matter which opponent you hit, they share their hit points.

#H Teamwork cards#
Put a Teamwork card in front of you. Both you and your teammate can use it. Each player has one Teamwork card in play: a new one replaces the old one, which goes to the discard pile. It is played only on your turn for the actions in its circle.

#H Empty seats#
The AI takes free seats. Online it plays on the PC of the room's host."""],

["Three", """Every player for themselves, 25 hit points each, turns go around the table.

#H The field#
Two of your Landscapes face the opponent on your left, two the opponent on your right.

#H First round#
The first two players cannot FLOOP or Fight on their first turn.

#H Opponent#
"Opponent" on a card is either of the two: if it matters, you choose. "Each opposing Creature" means the Creatures of both.

#H Dropping out#
The first player to lose all hit points drops out. Their cards leave the table and the other two finish 1 on 1, the pairs of Lanes stay as they were. The player who dropped out watches to the end. The last one standing wins."""],

["Ways to play", """#H One device#
Two people play on one device. Between turns a curtain hides the screen so your opponent cannot see your hand. If your opponent picks a card from their hand on your turn, their cards show on the screen: look away.

#H Online#
Play → Online. Make a room and send its code to a friend, or join by a friend's code. There is also a quick game, ranked games and play by IP. Both need the same version of the game. If the connection drops, the game pauses and goes on from the same point when the player is back.

#H Against the AI#
The AI plays by the same rules. You choose its strength when you pick the heroes."""],
]


const EN_PC := """#H Mouse and keys#
• Drag a card from your hand to a Lane, or click the card and then a lit Lane.
• Click your Creature or Building to open its menu: FLOOP, abilities, Fight.
• Click your deck to draw a card for an action.
• Click your frozen Landscape to thaw it by discarding a card.
• Right mouse button: look at any face-up card.
• Space: faster animations.
• F11: full screen.
• Esc: menu."""


const EN_TOUCH := """#H Touch#
• Drag a card from your hand to a Lane, or tap the card and then a lit Lane.
• Tap your Creature or Building to open its menu: FLOOP, abilities, Fight.
• Tap your deck to draw a card for an action.
• Tap your frozen Landscape to thaw it by discarding a card.
• Hold your finger on a face-up card to look at it.
• Back button: menu."""
