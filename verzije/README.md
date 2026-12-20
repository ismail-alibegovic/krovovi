# KROVOVI · Katalog prototipova

**[E+ · Mačji zalet](E-plus/)** je polazište za daljnje probe. **[E+ Tempo](E-plus-Tempo/)** zadržava domet i trajanje pritiska uz kraći let. [Pogledaj samo izmjene u fizici i tempu](razlike/E-plus-Tempo.md).

Ovdje je 18 varijanti u 13 projekata. A, B i C dijele prvu probu, D i E drugu, a N, O i P jednu arkadnu scenu. Svaka od tih varijanti ima svoj izbor unutar igre. U zadnjoj koloni možeš pratiti kako se kod mijenjao između proba.

| Verzija | Šta možeš preuzeti | Izvorni kod | Poređenje |
|---|---|---|---|
| [A · Sada](ABC/) | Izvorna kontrola za poređenje | [Dodir](ABC/proba/ritam.gd#L61) | [Plan A–C](ABC/KROVOVI-Plan.md) |
| [B · Ritam](ABC/) | Priprema idućeg skoka u letu | [Prenos pritiska](ABC/proba/ritam.gd#L135) | Tipka B |
| [C · Visine](ABC/) | Duže držanje za uspon, kraće za silazak | [Visine](ABC/proba/ritam.gd#L5) | Tipka C |
| [D · Kule](DE/) | Veće visinske razlike i luk skoka | [Fizika](DE/proba/visine.gd#L25) | [Od C](razlike/DE.md) |
| [E · Tri ribice](DE/) | Ribice i spašavanje mačića | [Položaji ribica](DE/proba/mahala.gd#L268) | Tipka E |
| [E+ · Mačji zalet](E-plus/) | Spas šapama i ručni zalet nakon tri savršena skoka | [Spas](E-plus/proba/zalet.gd#L87) · [Zalet](E-plus/proba/zalet.gd#L166) | [Od E](razlike/E-plus.md) |
| [E+ Tempo](E-plus-Tempo/) | 10% kraći let, 14% kraći ako je pripremljen u zraku | [Brzina](E-plus-Tempo/proba/zalet.gd#L6) · [Let](E-plus-Tempo/proba/mahala.gd#L128) · [Doskok](E-plus-Tempo/proba/mahala.gd#L275) | [Od E+](razlike/E-plus-Tempo.md) |
| [F · Trag šapa](F/) | Mali skok na istom krovu, šapa i cilj na krovu | [Domet](F/proba/trag.gd#L187) · [Prikaz](F/proba/proba.gd) | [Od E+](razlike/F.md) |
| [G · Na osjećaj](G/) | Izbor punog ili skraćenog traga | [Putanja](G/proba/trag.gd#L44) | [Od F](razlike/G.md) |
| [H · Krov po krov](H/) | Postepeno skraćivanje putanje po nivoima | [Dužina traga](H/proba/trag.gd#L28) | [Od G](razlike/H.md) |
| [I · Zlatni let](I/) | Zalet na jedan dodir, veći razmaci i dubina grada | [Razmaci](I/proba/trag.gd#L33) · [Zalet](I/proba/trag.gd#L329) · [Grad](I/proba/sokak.gd) | [Od H](razlike/I.md) |
| [J · Na krilima](J/) | Automatski zalet bez dodatnog dodira, U letu, Ritam i Luk | [Nastavak skoka](J/proba/odraz.gd#L95) | [Od I](razlike/J.md) |
| [K · Mačji skok](K/) | Inercija pri puštanju i postepeno spuštanje | [Luk i brzina](K/proba/odraz.gd#L176) | [Od J](razlike/K.md) |
| [L · Na šapama](L/) | Čučanj, istezanje i doček na prednje šape | [Faze](L/proba/odraz.gd#L411) · [Mačka](L/proba/scripts/gameplay/cat.gd) | [Od K](razlike/L.md) |
| [M · U trku](M/) | Trk po krovu, odraz na dodir i vježba | [Trk](M/proba/trka.gd#L31) | [Od L](razlike/M.md) |
| [N · Parkour](NOP/docs/ARCADE.md) | Dupli skok, odraz od zida i dimnjaka | [Skok](NOP/scripts/arcade/run.gd#L72) · [Dimnjak](NOP/scripts/arcade/run.gd#L195) | Tipka 1 |
| [O · Slingshot](NOP/docs/ARCADE.md) | Praćka i priprema sljedećeg odraza | [Povlačenje](NOP/scripts/arcade/run.gd#L93) | Tipka 2 |
| [P · Reflex](NOP/docs/ARCADE.md) | Automatsko odskakanje i upravljanje smjerom | [Kretanje](NOP/scripts/arcade/run.gd#L133) · [Odraz](NOP/scripts/arcade/run.gd#L204) | Tipka 3 |

## Kako isprobati

U Godotu 4.8 uvezi pojedinačni projekat iz njegove mape. Za A–M i E+ Tempo otvori `proba/project.godot` pa pritisni F5. Za N–P otvori [NOP/project.godot](NOP/project.godot), izaberi [scenes/arcade.tscn](NOP/scenes/arcade.tscn) i pritisni F6. Datoteka `.gdignore` u ovoj mapi sprečava da glavna igra uveze sve kopije odjednom.

Za HTML izdanje instaliraj Godotov predložak za Web i Python 3. U mapi pojedine probe pokreni `sh OBNOVI.sh` i otvori nastali `demo.html`. Za N–P pokreni `python3 tools/arcade/build.py` iz mape NOP. Izvezene igre možeš ponovo napraviti iz ovih izvora.

## Kako izdvojiti jednu promjenu

Primjer za brzinu iz E+ Tempo. U [zalet.gd](E-plus-Tempo/proba/zalet.gd#L169) igra bira brzinu prema tome je li igrač pripremio skok u letu. U [mahala.gd](E-plus-Tempo/proba/mahala.gd#L128) ta brzina utiče samo na prolazak kroz putanju. Prenesi oba dijela zajedno i provjeri [testove trajanja i dometa](E-plus-Tempo/proba/probe_tests/sprint.gd).

Za pregled drugih razlika iz korijena repozitorija možeš koristiti

```sh
git diff --no-index verzije/E-plus/proba/mahala.gd verzije/E-plus-Tempo/proba/mahala.gd
```

Poređenja prikazuju promjene u GDScriptu igre, bez testova i izvezenih datoteka. U svakoj mapi nalazi se cijeli izvorni projekat potreban za pokretanje probe. Za zajedničke resurse i autorska prava pogledaj CREDITS.md pojedinog paketa i [izvorni arkadni commit](https://github.com/ismail-alibegovic/krovovi/commit/1466937d17752279f2a0cc1cd9ffc1bae9b7a9c8).
