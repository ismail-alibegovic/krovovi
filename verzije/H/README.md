# KROVOVI · H · Krov po krov

Otvori **KROVOVI-Krov-po-krov.html** u novijem pregledniku s podrškom za WebGL 2 i DecompressionStream. Sve je u jednoj datoteci. Za uređivanje otvori **proba/project.godot** u Godotu 4.8.

## Kako se uči skok

Drži prst na ekranu i pusti za skok. Duže držanje daje snažniji odraz. Sljedeći skok možeš pripremiti već u letu. Kratkim dodirom pomjeraš mačku po krovu do ivice.

| Nivo | Dio leta koji vidiš pri ciljanju | Pomoć |
|---|---:|---|
| 1 · Prve šape | 100% | Cijeli luk, šapa na mjestu doskoka i poruka kada pustiti |
| 2 · Iznad mahale | 100% | Cijeli luk i šapa u boji, bez poruke o puštanju |
| 3 · Zlatni sat | 89% | Bijeli trag se gasi prije doskoka |
| 4 · Između munara | 78% | Vidiš dio spuštanja |
| 5 · Pismo iz Sarajeva | 67% | Ostaje veći dio uspona i vrh luka kod tipičnog skoka |
| 6 · Mače na kuli | 56% | Kratki trag iz probe G |

Od trećeg nivoa nema pokretne šape, zvučnog signala ni vibracije koji bi odali savršen trenutak za puštanje. Zlatni krug na krovu označava centar. Ribica označava mjesto za ulov. Tokom leta mačka za sobom ostavlja kratki trag. Kad sleti, vidiš kako je prošao skok.

Dugme **Idući nivo** postaje dostupno na zadnjem krovu, čak i ako nedostaju ribice. Tako možeš isprobati svih šest dužina u istoj igri. Na šestom nivou **Prvi nivo** pokreće novi krug. Ponavljanje nivoa zadržava njegovu dužinu traga. U pauzi vidiš taj postotak i možeš izabrati nivo. Izbor započinje novi pokušaj. Na širem ekranu za to služe i lukovi uz igru. U **Vježbi skokova** pomoć je uvijek puna. Povratak iz vježbe započinje odabrani nivo iznova.

## Mačići, zalet i spas

- Donesi mačetu najmanje tri od četiri ribice. Na idućem nivou igraš s nahranjenim mačetom. Za zlatnu šapu u istom pokušaju nahrani mače i spoji tri savršena doskoka. Mačići i šape ostaju zapamćeni dok je igra otvorena.
- Skokom s same ivice u zlatni krug možeš osvojiti i ribicu s tog krova.
- Nakon tri savršena doskoka mačka zasja ako preostaju barem dva krova. Povuci prema gore i pusti da jednim skokom preskočiš krov i pokupiš njegovu ribicu. Zalet možeš i sačuvati za kasnije.
- Ako se mačka uhvati za ivicu, brzo ponovo dodirni ekran. Imaš jedan spas po pokušaju. Prvi put dobijaš 2,2 sekunde, kasnije 1,05 sekundi. U vježbi imaš neograničeno vrijeme.

| Tipka | Radnja |
|---|---|
| Razmaknica | Skok ili spas |
| Strelica gore | Mačji zalet |
| P ili Escape | Pauza |
| 1–6 ili N | Odaberi nivo ili prijeđi na sljedeći |
| V | Vježba ili povratak u igru |
| Enter | Istaknuta radnja na kraju pokušaja ili nastavak iz pauze |
| R | Ponovi pokušaj |
| M | Isključi ili uključi zvuk |

## Šta posmatrati tokom probe

Odigrati drugi pa treći nivo bez preskakanja. Poslije prvog promašaja vrijedi pitati igrača šta će promijeniti u sljedećem skoku. Ako može procijeniti je li pustio prerano ili prekasno, provjeri može li tu procjenu iskoristiti već u idućem pokušaju. Na šestom nivou provjeri donosi li odluku o zaletu na vrijeme. Proba nema mrežnu analitiku.

## Odluke i provjere

U datoteci `proba/trag.gd` tabela `GUIDE_PERCENT` određuje koliki dio predviđenog vremena leta tačkice pokrivaju. Jednaki koraci od 11 postotnih poena spajaju punu putanju iz F i kratki trag iz G. U glavnoj igri nivo je jedini izvor te vrijednosti. `pack.py` iz iste tabele pravi prikaz za preglednik. Crtanje u `proba/proba.gd` odvojeno je od izračuna skoka, prihvatanja dodira, bodovanja i spašavanja.

Pokreni `sh OBNOVI.sh` u raspakovanom direktoriju. Potrebni su Godot 4.8, pripadajući predložak za Web i Python 3. Ako Godot nije na putanji, postavi `GODOT_BIN` na njegovu izvršnu datoteku. Skripta uvozi projekat, pokreće provjere i izrađuje `demo.html`.

Za provjeru samo ove promjene nakon uvoza pokreni

    godot --headless --path proba --fixed-fps 60 probe_tests/progression.tscn

Test simulira 30, 60 i 120 sličica u sekundi. Provjerava svih šest nivoa, uzorke prikazanog luka, odraz i doskok, pomoć pri ponavljanju, povratak iz vježbe, pripremu u letu, ribice, zalet, spas i zlatne šape. Ranije provjere F i G ostaju u projektu radi poređenja.
