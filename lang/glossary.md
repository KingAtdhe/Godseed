# Words that stay the same everywhere

All translations here are **machine-made** (Claude, 17 Dec 2026). No native speaker has read them. The voice: short, mythic, concrete; the game says "du / tu / tú / tu / você" to the player. Names of people (Kael, Hrafn, Kharzul, Vael) and the domains Umbra and Aurum stay as they are. The voices are English; a translation of a spoken line is its subtitle.

| English | de | fr | es | it | pt_BR |
|---|---|---|---|---|---|
| Keeper | Hüter | Gardien | Guardián | Custode | Guardião |
| Godseed | Göttersaat | Graine divine | Semilla divina | Seme divino | Semente divina |
| Godwell | Götterquell | Puits des Dieux | Pozo de los Dioses | Pozzo degli Dei | Poço dos Deuses |
| the Maker | der Schöpfer | le Créateur | el Hacedor | il Creatore | o Criador |
| the Hollow (plural) | die Hohlen | les Creux | los Huecos | i Vuoti | os Vazios |
| the Hollow Tide | die Flut der Hohlen | la Marée des Creux | la Marea de los Huecos | la Marea dei Vuoti | a Maré dos Vazios |
| lair | Bau | repaire | guarida | tana | covil |
| Guardian (of a Pass) | Wächter | Sentinelle | Centinela | Sentinella | Sentinela |
| Pass / Gate / Heart / shrine | Pass / Tor / Herz / Schrein | Col / Porte / Cœur / sanctuaire | Paso / Puerta / Corazón / santuario | Passo / Porta / Cuore / santuario | Passagem / Portão / Coração / santuário |
| Rite, Daily Rites | Ritus, Tagesriten | Rite, Rites du jour | Rito, Ritos diarios | Rito, Riti del giorno | Rito, Ritos diários |
| Aspect | Aspekt | Aspect | Aspecto | Aspetto | Aspecto |
| Age | Zeitalter | Âge | Era | Era | Era |
| Dominion (points) | Herrschaft | Suprématie | Supremacía | Supremazia | Supremacia |
| domain (of a god) | Domäne | domaine | dominio | dominio | domínio |
| Sigil / Relic / Ichor | Siegel / Relikt / Ichor | sceau / relique / Ichor | sello / reliquia / Icor | sigillo / reliquia / Icore | selo / relíquia / Icor |
| Faith | Glaube | foi | fe | fede | fé |
| Grain / Timber / Stone / Ore | Getreide / Holz / Stein / Erz | grain / bois / pierre / minerai | grano / madera / piedra / mineral | grano / legname / pietra / minerale | grãos / madeira / pedra / minério |
| Ember / Tide / Verdant | Glut / Flut / Hain | Braise / Marée / Sylve | Ascua / Marea / Verdor | Brace / Marea / Selva | Brasa / Maré / Verdor |
| Seed, Sapling, Awakened, Exalted, Ascendant | Samen, Setzling, Erwacht, Erhaben, Aufgestiegen | Graine, Pousse, Éveillé, Exalté, Ascendant | Semilla, Brote, Despierto, Exaltado, Ascendente | Seme, Germoglio, Risvegliato, Esaltato, Ascendente | Semente, Broto, Desperto, Exaltado, Ascendente |
| level / stage / tier / rank | Stufe / Phase / Rang / Grad | niveau / stade / palier / rang | nivel / etapa / grado / rango | livello / stadio / grado / rango | nível / estágio / grau / posto |
| march | Marsch | marche | marcha | marcia | marcha |
| Kinship | Sippe | Parenté | Afinidad | Affinità | Afinidade |
| Sanctum | Sanktum | Sanctum | Sagrario | Sacrario | Sacrário |
| the Wounded god | verwundet | blessé | herido | ferito | ferido |

## Rules

- A name or a number that the game fills in (%s, %d, {name}) has no gender or case the sentence could know: put it after a colon ("Angriff: %s"), not inside the grammar.
- German, French and Spanish write a space before %; the pieces `%%` (a percent sign in a text with values) and `{0%}` stay exactly as they are.
- `[one|more]` is a plural: "%d [Punkt|Punkte]". Leave it out when the word doesn't change.
- `%2$s` is the second value, for another word order.
- Buttons are short: the widest is about 24 letters, the map's left menu about 18.
- After a change: `python3 tools/text/lang.py --check`, then `tests/probes/lang_shots.gd` in that language.
