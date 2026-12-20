# KROVOVI · Ritam skoka i sljedećih pet nivoa

**Prva odluka** — probati povezane skokove u Putovanju kroz Sarajevo. Zadržati slikarstvo, mačku, igranje jednim palcem, zvuk i postojeće bodovanje. Prvo provjeriti da li se igrač spontano odluči za još jedan pokušaj.

## Šta osjeti igrač

Zamisli tri kuće u mahali. Pustiš prvi skok. Mačka je još u zraku, a ti već držiš za drugi. Dok šapama dotakne crijep, vidiš koliko ti treba do sljedećeg krova. Treći je niži pa pustiš ranije. Treći savršen doskok donosi postojeća tri dodatna boda. Želim da igrač može ući u taj ritam i da smije stati na bilo kojem krovu.

Danas se dodir koji počne u letu ili tokom animacije doskoka izgubi čak i ako ga igrač nastavi držati. Na prvom skoku u nivou **Prve šape**, pogodak u centar traži približno 0,89 s držanja i 0,54 s leta. Nakon običnog doskoka kontrola miruje još 0,26 s, a nakon savršenog 0,62 s. Najbolji potez zato dodaje 0,36 s čekanja. Smanjivanje vremena potrebnog za pun skok ujedno bi skratilo vrijeme za precizan pogodak. Prvo bih zadržao postojeću snagu skoka.

## Kako isprobati tri varijante

Otvori **KROVOVI-Ritam.html** u pregledniku. Pritisni i drži na prizoru, pa pusti u zlatnom dijelu trake. Širi svijetli dio predstavlja siguran doskok. Igra počinje u B. Promjena varijante ili nivoa vraća te na početak. Dugme **Ponovi** radi i tokom pada.

| Varijanta | Kako igrati | Šta uporediti |
|---|---|---|
| A · Sada | Pokušaj držati za drugi skok dok mačka leti. | Igra čeka da se mačka smiri. Na kraju vidiš broj propuštenih pritisaka. |
| B · Ritam | Drži za sljedeći skok još u letu ili odmah po dodiru krova. | Ista snaga i razmaci. Kamera ranije pokaže kuda ideš. Zvuk i bodovi se zadržavaju. |
| C · Visine | Ponovi B na istom nivou s usponima i silascima. | Za jednaku udaljenost uspon traži malo duže držanje, silazak kraće. |

**Prva proba** — na nivou 1 uporedi A i B. Za C probaj nivo 2 pa nivo 4. U četvrtom se već izmjenjuju kratki i dugi skokovi. Pritisni **Sakrij cilj** da provjeriš možeš li procijeniti skok po kućama i mački.

**Tipke** — razmaknica za skok, A/B/C za varijantu, 1–5 za nivo, R za ponavljanje, G za pomoć i M za zvuk. Na ekranu dugme s brojem nivoa prelazi na sljedeći nivo i vraća se na prvi poslije petog.

- B i C pamte jedan skok. Ako pustiš u letu nakon barem 0,16 s držanja, mačka odskoči čim sigurno doskoči. Vrlo kratak dodir započet u letu se otkazuje. Pad, prekid dodira, pauza i završetak nivoa brišu pripremu.
- U C se postojeći luk prilagođava visini krova. Uspon od 0,55 jedinica traži oko 0,077 s više za isti razmak. To je probna vrijednost. Prvi skok nivoa 1 ostaje isti, a drugi cilja približno 0,98 s umjesto 0,90 s iz centra.
- Pomoć pokazuje gdje pustiti. Može prikriti problem s čitanjem udaljenosti. Igrači trebaju pokušati i bez nje prije odluke o konačnom izgledu.

## Šta je izmjereno

U automatskoj simulaciji šest savršenih skokova na prvom nivou, od prvog pritiska do posljednjeg doskoka, pri 60 sličica u sekundi, A traje **11,50 s**, a B **6,38 s**. Oba daju **18 bodova**. A pritiska čim igra dozvoli, B počinje pripremu 0,15 s nakon svakog polijetanja. Ovaj primjer pokazuje koliko se čekanja može ukloniti. Ne mjeri kako će igrati ljudi.

Godot je prošao svih pet nivoa u tri varijante pri simuliranih 30, 60 i 120 sličica u sekundi. Svih 1.543 provjere su prošle. Za C je dodatno provjereno 46 skokova iz sredine i četiri ugla sigurne zone prethodnog krova. Svih 230 putanja može pogoditi centar unutar raspoloživog vremena. Web proba je otvorena lokalno u Chromiumu i WebKitu. Stvarni telefon i ljudski osjećaj kontrole tek treba provjeriti.

## Prijedlog za Sarajevo 6–10

Ovo je plan novih nivoa. Proba sadrži samo postojećih 1–5. Svaki novi nivo prvo pokaže ideju na širokom krovu, zatim traži preciznost i završava upečatljivim prizorom. Jedna zvjezdica za prolaz i dalje otvara sljedeći nivo.

| Nivo | Skokovi | Šta se igra | Dodatni cilj |
|---|---:|---|---|
| 6 · Uz sokak | 8 | Tri jednaka razmaka preko širokih kuća. Prvo ravno, onda dva mala uspona. Ravni predah, dva silaska i završetak na doksatu. | Pogodi tri centra. |
| 7 · Niz mahalu | 9 | Dva kratka silaska uvode ranije puštanje. Poslije ravnog vrta slijedi dug skok na nižu kuću. | Dva savršena doskoka zaredom. |
| 8 · Tri fenjera | 9 | Tri grupe od po tri skoka. Prvo kratko–kratko–dugo, zatim obrnuto. Na kraju povratak prvom ritmu uz uspon. Svaki treći krov pali fenjer. | Ostvari postojeći bonus za niz od tri. |
| 9 · Preko avlije | 10 | Dva puta vidiš isti par kuća. Drugi put je odredište više. Najteži skok vodi na širok vrt, da igrač ima mjesta za malu grešku. | Četiri savršena doskoka. |
| 10 · Svjetla Sarajeva | 12 | Tri kratke cjeline spajaju uspon, silazak i fenjere. Posljednji skok je širok. Prozori duž pređene rute zasvijetle i otkrije se nova razglednica. | Pet savršenih doskoka. |

**Kako učiniti visinu čitljivom** — na prvom usponu ponoviti isti razmak između istih kuća. Pokazati dužu fasadu, poravnati prozore prema ulici i staviti malu strelicu uz oznaku doskoka. Prvo pustiti igrača da uoči razliku. Ako bez trake dvije kuće izgledaju jednako, popraviti prikaz prije pooštravanja fizike.

**Još jedna ideja za zaseban test** — kad mačka zakači ivicu, sada se njiše 0,90 s pa uvijek padne. S animacijom pada prođe oko 1,92 s. Probati jedan spas šapom po pokušaju. Ako visi, kratko zasvijetle šape i igrač ima oko 0,45 s za novi dodir. Mačka se izvuče na rub, niz se prekida i nema savršenog pogotka. Ranije držanje ne smije automatski aktivirati spas. Kod potpunog promašaja ostaje pad. Ako ljudi počnu pritiskati nasumično na svakom skoku, skratiti pad i izostaviti spas.

## Kako donijeti odluku s testerima

1. Vratiti barem dio ljudi koji su prvi put prijavili čekanje. Pola neka krene s A, pola s B. Neka svako tri puta proba prvi nivo u obje verzije s istom postavkom pomoći. Prvi put ne objašnjavati novi gest.
2. Za svaki pokušaj zapisati broj uspješno pređenih krovova, propuštene pritiske u A, povezane skokove u B, pad odmah nakon pripreme i je li osoba sama ponovila igru. Za vrijeme porediti samo uspješne prolaze istog nivoa. Proba prikazuje rezultat po pokušaju i ne šalje statistiku.
3. Poslije toga pitati „Šta se dogodilo na zadnjem skoku?“ i „Koju bi verziju još jednom odigrao?“ Ako je B brži, ali ljudi često polete protiv svoje volje, prvo testirati da puštanje prije doskoka otkazuje pripremu. Držanje preko doskoka ostaje.
4. Tek onda uporediti B i C na istom drugom nivou bez pomoći. Pokazati dva krova i pitati za koji treba držati duže. Ako to ne mogu procijeniti, zadržati B i blage vizuelne visine dok prikaz ne bude jasniji.

## Zarada i povratak u igru

Putovanje bih ostavio bez prekida. U slobodnom Endless modu bih tek nakon što igrač obori ili skoro dostigne lični rekord ponudio jedan dobrovoljan nastavak s posljednjeg sigurnog krova. Prvo sačuvati regularni rezultat. Nastavak se vodi odvojeno. **Ponovi odmah** ostaje dostupan i kad reklama nije spremna. Druga proba može nuditi duple osnovne novčiće umjesto nastavka. U istoj rundi ide samo jedna ponuda.

Porediti broj ponovnih igara, povratak sutradan i prihod po aktivnom igraču s grupom bez ponude. Ako se reklamom produži jedna partija, a ljudi se manje vraćaju, to je razlog za promjenu ponude. U ovoj probi reklame nisu uključene.

## Granica promjene u Godotu

Osnova je lokalna grana `feature/journey-mode`, revizija `0c9dad0`. Proba je zaseban projekat. `ritam.gd` nasljeđuje `Game`, a `proba.gd` upravlja izborom varijanti. Za C se mijenjaju zasebne kopije nivoa u memoriji. Nema promjene u izvornom projektu, redovnom napretku ili online rezultatima.

Ako test uspije, prvo uvesti B u Journey. Trenutni `scripts/online/ranked_replay.gd` u najraniji sljedeći pritisak uračunava let i 260 ili 620 ms nakon doskoka uz malu toleranciju. Prije uvođenja u rangiranu igru treba verzionirati pravila i uskladiti klijenta, provjeru rezultata i testove ponavljanja. Visinu i spašavanje uvoditi odvojeno.
