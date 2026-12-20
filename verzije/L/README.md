# KROVOVI · L · Na šapama

Otvori **KROVOVI-Na-sapama.html** u novijem pregledniku s podrškom za WebGL 2 i DecompressionStream. Igra je u jednoj datoteci i radi lokalno. Za uređivanje u Godotu 4.8 otvori **proba/project.godot**.

## Šta probati na prvom krovu

| Način | Pritisak | Puštanje |
|---|---|---|
| A · U letu | Mačka kratko čučne, odskoči i sama započinje spuštanje. | Pusti kad sjenka uđe u zlatni krug. Mačka će još malo produžiti. |
| S · Ritam | Mačka čučne, a iskre joj se približavaju. | Pusti na zlatni bljesak za savršen skok ili na tirkizni za ribicu. Obrati pažnju i na zvuk. |
| D · Luk | Drži za jači odraz. | Pusti kad procijeniš da će skok biti dovoljno dug. Ovo je način ciljanja iz verzije I. |

Način biraš prije prvog skoka ili u pauzi. Izbor pokreće novi pokušaj na istom nivou. Na širem ekranu možeš koristiti i tri dugmeta uz igru. Odabrani način ostaje aktivan na svih šest nivoa do sljedeće promjene. U načinu Luk vidiš redom 100%, 100%, 89%, 78%, 67% i 56% vremena leta. Druga dva načina nemaju nacrtanu putanju.

## Zalet bez četvrtog dodira

Pogodi sredinu tri krova zaredom. Pri trećem kontaktu mačka se odmah sama odbija ako preostaju najmanje dva krova. Preskače jedan krov, slijeće na sljedeći i pokupi sve ribice s ta dva krova. Taj doskok vrijedi kao prvi savršeni skok u novom nizu. Kad preostane samo jedan krov, završni skok ostaje pod tvojom kontrolom.

Za provjeru na prvom nivou pokušaj prvo pogoditi tri zlatna kruga. Nakon trećeg puštanja skloni prst s ekrana. Mačka će se sama odbiti i sletjeti na peti krov. Za mače ti trebaju tri od ukupno četiri ribice. Za zlatnu šapu spoji tri savršena skoka i nahrani mače u istom pokušaju. Kratkim dodirima možeš prići ivici pa pogoditi sredinu sljedećeg krova za istovremeni ulov i savršen skok.

- U načinu U letu držanje tokom spuštanja ili zlatnog leta pokreće sljedeći skok čim mačka sleti. Ako pustiš prije doskoka, mačka će sačekati. U načinu Ritam ili Luk već u letu možeš pripremiti snagu idućeg odraza.
- Treći savršeni skok sam pokreće zalet. Raniji dodatni dodir na putu do trećeg doskoka neće pokrenuti neželjeni skok poslije zaleta.
- Ako mačka uhvati rub, odmah ponovo dodirni ekran. Jedan spas je moguć po pokušaju. Prvi put dobijaš 2,2 sekunde, poslije 1,05 sekundi.
- Ako otvoriš pauzu dok držiš mačku u letu, poslije nastavka ponovo pritisni i drži da nastaviš s iste tačke.
- U vježbi prvo probaj kratki skok i spašavanje. Spas u vježbi pokazuje automatski zalet, a poslije toga vježbaš savršen skok s punim lukom. Povratak u igru pokreće odabrani nivo iznova.
- Dolazak do zadnjeg krova otvara sljedeći nivo čak i ako nisi skupio tri ribice. Mačići i zlatne šape ostaju zapamćeni dok je igra otvorena.

| Tipka | Radnja |
|---|---|
| Razmaknica | Skok ili spas |
| A, S, D | U letu, Ritam, Luk |
| P ili Escape | Pauza |
| 1–6 ili N | Izbor nivoa ili prelazak na sljedeći |
| V | Vježba ili povratak u igru |
| Enter | Istaknuta radnja na kraju pokušaja ili nastavak iz pauze |
| R | Ponovi pokušaj |
| M | Zvuk |

## Tehničke odluke

Sva tri načina koriste šest ruta i razmake iz verzije I, isti obračun doskoka, spašavanja i bodova. U skripti proba/odraz.gd zalet nastaje nakon upisa bodova za treći doskok u istom koraku simulacije. Nema odbrojavanja. Ulaz prije tog doskoka i priprema nakon odraza obrađuju se odvojeno.

Verzija L zadržava vrijeme skoka iz K. U načinu U letu pritisak se računa od prvog trenutka. Prvih 75 ms mačka se spušta na šape, a zatim se izdužuje do vrha skoka. Prednje šape ostaju oslonjene prvih 65 ms doskoka. Pri automatskom zaletu taj dodir traje 52 ms. Prikaz koristi vrijeme igre i postojeće crteže mačke. Bodovanje i domet ostaju zasebni. Visina prati dvije parabole sa zajedničkim vrhom. Mačka okreće tijelo prema krovu već pri spuštanju. Pri puštanju zadržava vertikalnu brzinu, a kretanje naprijed postepeno usporava do doskoka. Sjenka se crta samo na krovu ispod mačke. U načinu Ritam stari proračun predviđenog doskoka upravlja iskricama i zvukom. Luk ostaje za direktno poređenje s verzijom I.

## Ponovna izrada

Potrebni su Godot 4.8 s predloškom za web i Python 3. U raspakovanom direktoriju pokreni

    sh OBNOVI.sh

Ako Godot nije na putanji, postavi GODOT_BIN na njegovu izvršnu datoteku. Skripta uvozi projekat, pokreće provjere i izrađuje demo.html. Za izdvojenu provjeru nakon uvoza pokreni

    godot --headless --path proba --fixed-fps 60 probe_tests/progression.tscn

Provjera simulira 30, 60 i 120 sličica u sekundi. Obuhvata tri načina skakanja, završavanje nivoa, tačan trenutak automatskog odraza, domet, prekid niza, dodatne dodire, pauzu, ulov, spašavanje i povratak iz vježbe.
