# Words that stay the same everywhere

All translations here are **machine-made** (Claude, 17 Dec 2026). No native speaker has read them. The voice: short, mythic, concrete; the game says "du / tu / tú / tu / você / ty" to the player. Polish (18 Dec 2026, also machine-made) avoids the player's gender: impersonal past ("Zasadzono boga"), a name after a colon; plurals take three forms, "%d [Pieczęć|Pieczęcie|Pieczęci]" (1, 2-4 but not 12-14, the rest). The gods speak in their own gender: Kharzul and Nocthis as men, Merrowen, Sylvara and Solenne as women. Names of people (Kael, Hrafn, Kharzul, Vael) and the domains Umbra and Aurum stay as they are. The voices are English; a translation of a spoken line is its subtitle.

| English | de | fr | es | it | pt_BR | pl |
|---|---|---|---|---|---|---|
| Keeper | Hüter | Gardien | Guardián | Custode | Guardião | Strażnik |
| Godseed | Göttersaat | Graine divine | Semilla divina | Seme divino | Semente divina | Boskie Ziarno |
| Godwell | Götterquell | Puits des Dieux | Pozo de los Dioses | Pozzo degli Dei | Poço dos Deuses | Boskie Źródło |
| the Maker | der Schöpfer | le Créateur | el Hacedor | il Creatore | o Criador | Stwórca |
| the Hollow (plural) | die Hohlen | les Creux | los Huecos | i Vuoti | os Vazios | Wydrążeni |
| the Hollow Tide | die Flut der Hohlen | la Marée des Creux | la Marea de los Huecos | la Marea dei Vuoti | a Maré dos Vazios | Fala Wydrążonych |
| lair | Bau | repaire | guarida | tana | covil | legowisko |
| Guardian (of a Pass) | Wächter | Sentinelle | Centinela | Sentinella | Sentinela | Wartownik |
| Pass / Gate / Heart / shrine | Pass / Tor / Herz / Schrein | Col / Porte / Cœur / sanctuaire | Paso / Puerta / Corazón / santuario | Passo / Porta / Cuore / santuario | Passagem / Portão / Coração / santuário | Przełęcz / Brama / Serce / chram |
| Rite, Daily Rites | Ritus, Tagesriten | Rite, Rites du jour | Rito, Ritos diarios | Rito, Riti del giorno | Rito, Ritos diários | Obrzęd, Obrzędy dnia |
| Aspect | Aspekt | Aspect | Aspecto | Aspetto | Aspecto | Aspekt |
| Age | Zeitalter | Âge | Era | Era | Era | Era |
| Dominion (points) | Herrschaft | Suprématie | Supremacía | Supremazia | Supremacia | Dominacja |
| domain (of a god) | Domäne | domaine | dominio | dominio | domínio | domena |
| Sigil / Relic / Ichor | Siegel / Relikt / Ichor | sceau / relique / Ichor | sello / reliquia / Icor | sigillo / reliquia / Icore | selo / relíquia / Icor | Pieczęć / Relikwia / Ichor |
| Faith | Glaube | foi | fe | fede | fé | Wiara |
| Grain / Timber / Stone / Ore | Getreide / Holz / Stein / Erz | grain / bois / pierre / minerai | grano / madera / piedra / mineral | grano / legname / pietra / minerale | grãos / madeira / pedra / minério | zboże / drewno / kamień / ruda |
| Ember / Tide / Verdant | Glut / Flut / Hain | Braise / Marée / Sylve | Ascua / Marea / Verdor | Brace / Marea / Selva | Brasa / Maré / Verdor | Żar / Przypływ / Zieleń |
| Seed, Sapling, Awakened, Exalted, Ascendant | Samen, Setzling, Erwacht, Erhaben, Aufgestiegen | Graine, Pousse, Éveillé, Exalté, Ascendant | Semilla, Brote, Despierto, Exaltado, Ascendente | Seme, Germoglio, Risvegliato, Esaltato, Ascendente | Semente, Broto, Desperto, Exaltado, Ascendente | Nasiono, Sadzonka, Przebudzony, Wywyższony, Wzniesiony |
| level / stage / tier / rank | Stufe / Phase / Rang / Grad | niveau / stade / palier / rang | nivel / etapa / grado / rango | livello / stadio / grado / rango | nível / estágio / grau / posto | poziom / etap / stopień / ranga |
| march | Marsch | marche | marcha | marcia | marcha | marsz |
| Kinship | Sippe | Parenté | Afinidad | Affinità | Afinidade | Pokrewieństwo |
| Sanctum | Sanktum | Sanctum | Sagrario | Sacrario | Sacrário | Sanktuarium |
| the Wounded god | verwundet | blessé | herido | ferito | ferido | ranny |

## Rules

- A name or a number that the game fills in (%s, %d, {name}) has no gender or case the sentence could know: put it after a colon ("Angriff: %s"), not inside the grammar.
- German, French and Spanish write a space before %; the pieces `%%` (a percent sign in a text with values) and `{0%}` stay exactly as they are.
- `[one|more]` is a plural: "%d [Punkt|Punkte]". Leave it out when the word doesn't change.
- `%2$s` is the second value, for another word order.
- Buttons are short: the widest is about 24 letters, the map's left menu about 18.
- After a change: `python3 tools/text/lang.py --check`, then `tests/probes/lang_shots.gd` in that language.
