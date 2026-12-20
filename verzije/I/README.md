# KROVOVI · I · Zlatni let

Za igru otvori **KROVOVI-Zlatni-let.html** u novijem pregledniku koji podržava WebGL 2 i DecompressionStream. Igra radi lokalno. Za uređivanje otvori **proba/project.godot** u Godotu 4.8.

## Prva proba

1. Drži prst ili razmaknicu. Za savršen skok pusti kad šapa pozlati. Na prvom nivou ciljaj zlatni krug na prva tri krova.
2. Poslije tri savršena doskoka zaredom mačka zasja, a zlatni luk vodi preko sljedećeg krova.
3. Samo dodirni ekran i pusti. Čak i kratak dodir pokreće zalet. Jačina se bira automatski. Možeš pripremiti dodir i dok je mačka u trećem skoku.
4. Mačka preskače jedan krov, doskače u sredinu drugog i pokupi sve ribice s ta dva krova. To je jedan savršen doskok za novi niz. Idući skok ponovo kontrolišeš.

Automatski zalet vrijedi za prvi sljedeći skok kad preostaju najmanje dva krova. Ako želiš zastati, mačka će sačekati na krovu. Pauza ili otkazan dodir čuva zalet. Običan doskok i spašavanje prekidaju niz. Kratki koraci po istom krovu prije zaleta zadržavaju niz. Kad su sva tri znaka zlatna, i najkraći dodir koristi zalet.

## Šest nivoa

| Nivo | Vidljivi dio običnog skoka |
|---|---:|
| 1 · Prve šape | 100% |
| 2 · Iznad mahale | 100% |
| 3 · Zlatni sat | 89% |
| 4 · Između munara | 78% |
| 5 · Pismo iz Sarajeva | 67% |
| 6 · Mače na kuli | 56% |

Poruka za puštanje nestaje na drugom nivou. Od trećeg nivoa bijeli trag se završava prije doskoka. Zlatni zalet uvijek pokazuje svoj puni luk, jer je njegov doskok već određen.

- Za mače skupi najmanje tri od četiri ribice. Za zlatnu šapu u istom pokušaju nahrani mače i spoji tri savršena doskoka.
- Priđi ivici kratkim dodirima i pogodi zlatni krug za savršen doskok s ribicom.
- Kad se mačka uhvati za ivicu, dodirni ekran ponovo. Imaš jedan spas po pokušaju. Prvi put dobijaš 2,2 sekunde, kasnije 1,05 sekundi. U vježbi imaš neograničeno vrijeme.
- Dolazak do zadnjeg krova otvara sljedeći nivo i bez sve tri ribice. Mačići i zlatne šape ostaju zapamćeni dok je proba otvorena.
- U pauzi možeš birati nivo i vježbati zalet nakon spašavanja. Ulazak u vježbu i izbor nivoa započinju novi pokušaj.

| Tipka | Radnja |
|---|---|
| Razmaknica | Skok, zalet ili spas |
| P ili Escape | Pauza |
| 1–6 ili N | Odaberi nivo ili prijeđi na sljedeći |
| V | Vježba ili povratak u igru |
| Enter | Istaknuta radnja na kraju pokušaja ili nastavak iz pauze |
| R | Ponovi pokušaj |
| M | Uključi ili isključi zvuk |

## Izvedba i odluke

Razmak između centara krovova povećan je za približno 1,5 jedinica. Na nekim usponima pomjeren je zavoj da završni krov ne zakloni polazište zaleta. Izmjene se primjenjuju na kopije šest ruta. Preračunavanje dometa koristi prethodne udaljenosti za očuvanje ritma pri skoku iz centra. S drugih tačaka na krovu osjećaj skoka može se malo promijeniti.

Zalet se aktivira na puštanje kako bi igrač birao trenutak polaska i mogao pripremiti skok u letu. Pri skretanju zlatni trag i mačka prate isti zakrivljeni put. Visina se računa prema najvišem od tri krova. Ribice s oba krova pripisuju se tek pri doskoku kako automatski izbor putanje ne bi onemogućio ulov. Kamera širi kadar već tokom trećeg savršenog skoka. Tamniji krovovi, mahala u daljini i osvijetljena ulica pomažu razlikovati aktivne zgrade od pozadine.

Za poređenje s verzijom H probaj prvi i šesti nivo. Posmatraj prepozna li igrač zlatni zalet i pripremi li idući skok još u letu.

## Ponovna izrada

Pokreni naredbu u raspakovanom direktoriju uz Godot 4.8 s predloškom za web i Python 3.

    sh OBNOVI.sh

Ako Godot nije na putanji, postavi GODOT_BIN na izvršnu datoteku Godota. Skripta uvozi projekat, provjerava ranije mehanike i novu verziju te pravi demo.html. Za izdvojenu provjeru nakon uvoza koristi

    godot --headless --path proba --fixed-fps 60 probe_tests/progression.tscn

Testovi na 30, 60 i 120 simuliranih sličica u sekundi obuhvataju pripremu tokom leta, dodir i dugo držanje, prekid niza, pauzu i otkazivanje, ribice, spas, zlatne šape, širinu prolaza i putanju preko srednjeg krova.
