# KROVOVI · E1 / Living Rooftop Dioramas

**Odluka:** preporučujem **A / Kaldrma i avlija**, uz disciplinu osvjetljenja iz B. Sarajevo odozgo treba biti niz nastanjenih mahala, ne niz lebdećih platformi. Za prepoznavanje mjesta važniji su odnos sokaka, kapije i avlije nego dodavanje razgledničkih znamenitosti.

## Tri pravca, isti kadar

| Smjer | Kompozicija i materijal | Šta dobivamo / šta paziti |
|---|---|---|
| **A · Kaldrma i avlija** | Uski sokak ulazi u osunčanu kamenu plohu, zatim skreće prema avliji. Neujednačena kaldrma, niski zid, zelenilo, šadrvan kao mirna tačka i jedan prolaznik. | Najviše lokalnog karaktera. Zadržati nepravilnost ploča, ali finu teksturu i svjetiljke držati slabijim od ciljnog krova. |
| **B · Plavi sat** | Tamnije kamene trake, bočne stepenice i dva sloja drveća. Jedan jantarni fenjer, dok su duboke sjene hladne. | Odlična hijerarhija kadra i najmirniji ton, ali konkretni detalji ulice teže se čitaju na telefonu pri slabijoj svjetlini. |
| **C · Kamene terase** | Šire ploče, niski potporni zidovi, vrtne terase i prigušeni biljni detalji. Više vidljivih nivoa u prednjem planu. | Najjasnija prostorna struktura. Strogi ritam terasa bolje radi kao povremeni odsječak na brdu; kao pravilo po cijelom Sarajevu lako djeluje previše uredno. |

## Vizuelna pravila

- **Hijerarhija:** mačka i ciljni krov → ostali krovovi → detalji fasada → ulica → udaljene siluete i nebo. Bez svijetlih uličnih lokvi neposredno uz cilj, bez magle kao maske za spojeve. Silueta mačke i cijeli sljedeći rub moraju se čitati u portretu bez zumiranja.
- **A, paleta:** podloga `#242C37`, sjena kamena `#535251`, istrošeni kamen `#797367`, tamno drvo `#383736`, fenjer `#C59556`, mahovinsko zelenilo `#425A51`. Postojeći crijep, topli prozori i krovna oznaka ostaju netaknuti. B: hladni kamen `#34465A` i `#596A79`, fenjer `#BB9368`. C: `#302B3B`, `#57505E`, `#807474`, prigušeno zelenilo `#58625A`.
- **Materijal:** obojene plohe i lokalna sitna tekstura, umjesto šuma preko cijele slike. Kaldrma: blage razlike među komadima i povremeni istrošeni rub. Fasade: krečni malter, drvo i kamen; krovovi: postojeći crijep i jasno vidljiva ravnina doskoka. Naslon kuće na ulicu rješavati kontaktnom sjenom, ne crnim klinom.
- **Svjetlo:** zadržati postojeći sumrak. Fenjer ima malu toplu jezgru i kratak pad svjetla po tlu, bez jakog bloom efekta. Udaljenost dobiti smanjenjem kontrasta i zasićenosti, ne zamagljivanjem ivica doskoka.
- **Kretanje:** u E2 probati jedan spor prolaz po dijelu sokaka ili kratko pomjeranje zavjese, ne oboje u istom malom kadru. Izbjegavati reakciju ambijenta na sam doskok. Koncepti E1 su zamrznuti kadrovi; nema nove ambijentalne animacije ni zvuka.
- **Tipografija:** zadržati sadašnji HUD. Za E6: postojeći bezserifni brojčani stil za rezultat i kratke oznake; serifni naglasak zadržati za naslov ili posebne trenutke, ne za male mobilne oznake. E1 nema UI redizajn.

## Stabilna tehnička osnova

Odobreni Sarajevo commit: `87358c8`. Godot 2D, portretni logički viewport 720 × 1280. U `Iso` je dimetrijska projekcija: `x = 46(u − v)`, `y = 12.65(u + v) − 50z`; vertikale fasade su stvarno vertikalne, a osnove slijede iste dvije dijagonale. `CameraRig` zadržava jednaku x/y skalu (raspon 0,52–1,14), uokviruje čitljivu krovnu plohu i predviđa prostor iznad putanje. `RooftopGeometry` ostaje autoritet za položaj, visinu i zonu doskoka. Ulice u E1 su odvojeni crtež na 2D čvoru sa zajedničkom projekcijom, ne dio geometrije krovova. Položaj ulice koreografiran je za jedan kadar, nije proceduralno rješenje za Endless. Kritične veličine provjeravati na realnom uređaju, ne iz ovih PNG-ova.

**Za E2, nakon odobrenja:** ostati na 2.5D. Segmenti ulica i terase izvode se iz vizuelnih otisaka kuća i povezuju na kotama tla; ako se visine ne mogu prirodno spojiti, koristiti niski potporni zid ili stepenice. Vizuelni seed izdvojiti od route seeda. Slojeve pripremiti izvan vidnog polja i reciklirati iza kamere. Početi s teksturnim atlasom i jednim aktivnim ambijentalnim detaljem; selektivni 3D razmotriti samo za pravljenje asseta za pečenje u teksturu ako olakšava perspektivu. Mjeriti trošak na reprezentativnom telefonu i u dugoj Endless sesiji. Uporediti donji dio prije/poslije i snimiti najmanje 20 uzastopnih skokova. Nema tvrdnje o stabilnih 60 FPS bez mjerenja.

## Reference i šta iz njih uzimamo

- [Monument Valley · ustwo](https://ustwo.com/blog/monument-valley-out-now/): jasna kompozicija i prazni prostori oko primarnog oblika. Ne preuzimati optičke iluzije: u KROVOVIMA je procjena udaljenosti mehanika.
- [Townscaper · Oskar Stålberg](https://store.steampowered.com/app/1291340/Townscaper/): detalje birati u odnosu na susjedne dijelove; ulica nije nasumično nabacana dekoracija.
- [Dordogne · Focus Entertainment](https://www.focus-entmt.com/en/games/dordogne): ručni trag je najjači na pojedinačnim materijalima; plohe za doskok mogu ostati oštre.
- [The Gardens Between · The Voxel Agents](https://thevoxelagents.com/presskit/sheet.php?p=the_gardens_between): izolovana kompozicija minijaturnog svijeta i odabrani predmeti koji pričaju priču bez gužve.
- [Tiny Glade · Pounce Light](https://store.steampowered.com/app/2198150/Tiny_Glade/): proceduralni detalj treba proizlaziti iz strukture, npr. stepenica iz visinske razlike, a ne iz nasumičnog ukrasa.
- [Alto’s Odyssey · Team Alto](https://altosodyssey.com/press/): dugi ritam krajolika i promjena svjetla bez mijenjanja logike kretanja; za E2 dovoljna je jedna dosljedna paleta.
- [Old Man’s Journey · Broken Rules](https://www.brokenrul.es/presskit/Old_Mans_Journey/about.html): preklop ilustriranih nivoa daje dubinu bez zamućenja igrivog ruba.
- [Visit Sarajevo · Svrzina kuća](https://www.visitsarajevo.ba/listings/svrzos-house/) i [mahalе i čaršija](https://www.visitsarajevo.ba/neighborhoods-of-sarajevo/): skromna ulična strana i bogatija unutrašnja avlija; radionice i konkretni urbani odnosi kao model, ne kopija kuće.

U korisnikovim slikama čitaju se cinkane mansarde, ritam balkona, kamen i geometrija ugaonih zgrada za **Pariz**; plavosivi drveni erker i crijep za **Istanbul**. Za budući Istanbul: uska stepenasta ulica, drveni istaci, trgovina pri dnu i tek na horizontu Bosfor. Za Pariz: ugaono pročelje i dugi vijenci, mat cink, platnena tenda i srebrnosivo svjetlo. Oba grada zahtijevaju svoje proporcije, siluete i ritam ulice. Ovdje ih nisam implementirao niti koristio kao zamjenu za odobrene sarajevske kuće.

## Opseg provjere

E1 je interni prikaz režije, bez promjena u proizvodnoj sceni, gameplayu, korisničkim podacima, izvozu ili glavnoj grani. Reproducibilna testna scena: `res://tests/visual/living_dioramas_e1.tscn`. Ona zamrzava isti Classic kadar prije iscrtavanja tri koncepta, pa je uporedni prikaz namjerno bez razlike u korisničkom sučelju i vremenu. Odobreni raniji video i radni kadrovi sačuvani su izvan promjena projekta.

U Godotu na Macu je testni kadar dobijen nakon tri uzastopna doskoka iste Classic rute (seed 1729, 9 bodova). To nije mjerenje FPS-a, test telefona niti E2 Endless prototip.
