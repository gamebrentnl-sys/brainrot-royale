# Aura Royale (werktitel)

Een real-time 1v1 torengevecht op Roblox met eigen anime-helden. De resource heet **Aura**.
(De repo en de place heten nog `brainrot-royale` / Brainrot Royale; dat is alleen een technische naam.)

Deze repo bevat de **code** van de game. Modellen, de map en de UI-art bouw je in Roblox Studio en sla je op in de Roblox-cloud. **Rojo** is de brug: het zet de code uit deze map live in Studio.

## Wat staat waar

| Map in deze repo | Waar het in Studio verschijnt | Waarvoor |
| --- | --- | --- |
| `src/server` | ServerScriptService > Server | Code die op de server draait (gevechten, trofeeën, opslaan) |
| `src/client` | StarterPlayer > StarterPlayerScripts > Client | Code op het apparaat van de speler (UI, besturing) |
| `src/shared` | ReplicatedStorage > Shared | Code en instellingen die server en client allebei gebruiken |

Bestandsnamen bepalen het soort script:

- `Iets.server.luau` wordt een **Script** (server)
- `Iets.client.luau` wordt een **LocalScript** (speler)
- `Iets.luau` wordt een **ModuleScript** (wordt door andere scripts ingeladen)

Alles wat niet in deze tabel staat, zoals Workspace, Lighting en je UI in StarterGui, beheer je gewoon in Studio. Rojo laat dat met rust.

---

## Eenmalige installatie (Windows)

Je hebt al geïnstalleerd: **Roblox Studio**, **GitHub Desktop** en **Visual Studio Code**.

### Stap 1. Repo downloaden met GitHub Desktop

1. Open **GitHub Desktop**.
2. Klik bovenin op **File** > **Clone repository...**.
3. Kies het tabblad **GitHub.com** en selecteer **gamebrentnl-sys/brainrot-royale**.
4. Bij **Local path** mag de standaardmap blijven staan (meestal `Documenten\GitHub\brainrot-royale`).
5. Klik op **Clone**.

### Stap 2. Map openen in VS Code

1. In GitHub Desktop: klik bovenin op **Repository** > **Open in Visual Studio Code**.
2. Vraagt VS Code of je de map vertrouwt? Klik op **Yes, I trust the authors**.
3. Rechtsonder vraagt VS Code misschien of je de aanbevolen extensies wilt installeren. Klik op **Install**. (Dit zijn Luau LSP, StyLua en Selene: kleurtjes, foutmeldingen en automatische opmaak.)

### Stap 3. Rokit installeren

Rokit is een klein programma dat de juiste versie van Rojo en de andere tools voor je installeert.

1. Open in VS Code bovenin het menu **Terminal** > **New Terminal**. Onderin opent een venster (PowerShell).
2. Plak dit commando en druk op Enter:

   ```powershell
   Invoke-RestMethod https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1 | Invoke-Expression
   ```

3. Als het klaar is: **herstart je computer**. Dat is nodig, anders kent Windows het commando `rokit` nog niet.

### Stap 4. Tools installeren

1. Open de map weer in VS Code (GitHub Desktop > **Repository** > **Open in Visual Studio Code**) en open een terminal (**Terminal** > **New Terminal**).
2. Typ en druk op Enter:

   ```powershell
   rokit install
   ```

3. Vraagt Rokit of je een tool vertrouwt (*trust*)? Typ `y` en druk op Enter. Dat gebeurt één keer per tool.
4. Controleer of het gelukt is:

   ```powershell
   rojo --version
   ```

   Je ziet nu iets als `Rojo 7.7.1`.

### Stap 5. Rojo-plugin in Studio installeren

1. **Sluit Roblox Studio** als het open staat.
2. Typ in de terminal:

   ```powershell
   rojo plugin install
   ```

   Zo krijg je precies de plugin die bij jouw Rojo-versie hoort.
3. Open Roblox Studio. Bovenin, bij het tabblad **Plugins**, staat nu een knop **Rojo**.

### Stap 6. Eerste keer koppelen

1. Typ in de terminal van VS Code:

   ```powershell
   rojo serve
   ```

   Je ziet `Rojo server listening` met het adres `localhost:34872`. **Laat dit venster open**, anders stopt de koppeling.
2. Open Roblox Studio en kies **Baseplate** om een nieuwe place te maken.
3. Klik op **Plugins** > **Rojo**. Er opent een paneel. Klik op **Connect**.
4. Rojo vraagt misschien om de wijzigingen te bevestigen. Klik op **Accept**.
5. Klik op **Play** (of druk op F5). Je ziet de arena en onderin je kaarten. Open ook **View** > **Output**: daar staat `Server gestart, versie ...`.

Zie je de arena? Dan werkt alles.

### Stap 7. Place opslaan in de Roblox-cloud

1. Stop het testen (Stop-knop of Shift+F5).
2. Klik op **File** > **Publish to Roblox**.
3. Kies **Create new experience**, noem hem **Brainrot Royale** en klik op **Create**.

Vanaf nu open je deze place via Studio (bij **My Games**) en niet meer als nieuwe Baseplate.

---

## Elke keer dat je gaat werken

1. **GitHub Desktop**: klik op **Fetch origin** en daarna op **Pull origin** als die knop verschijnt. Zo haal je de nieuwste code binnen die Claude heeft geschreven.
2. **VS Code**: open de map en typ in de terminal `rojo serve`.
3. **Roblox Studio**: open de place Brainrot Royale, klik op **Plugins** > **Rojo** > **Connect**.
4. Werk in Studio aan modellen en UI. Sla op met **File** > **Publish to Roblox** (of Ctrl+Alt+P).
5. Heb je zelf code veranderd in VS Code? Ga naar **GitHub Desktop**, typ links onderin een korte omschrijving, klik op **Commit to main** en daarna op **Push origin**.

Belangrijk: verander code alleen in VS Code, niet in Studio. Bij scripts die Rojo beheert, overschrijft Rojo je Studio-wijzigingen.

## Het gevecht tegen de bot

Druk in Studio op **Play** (met Rojo verbonden) en klik in de lobby op **GEVECHT!**. Je ziet van bovenaf een arena met gras, een rivier en twee bruggen. Jij bent **blauw** (onder), de bot is **rood** (boven). Na het aftellen (3, 2, 1, Vechten!) begint het gevecht.

- **Kaart spelen:** tik of klik onderin op een kaart. Er verschijnt een groen vlak: daar mag je neerzetten. Tik of klik daarna op de arena. Op pc kun je ook de toetsen **1** tot **4** gebruiken en **Esc** om te annuleren.
- **Aura:** de paarse balk onderin. Elke kaart kost Aura (het paarse rondje op de kaart). Je hebt er maximaal 10. In de laatste minuut laadt Aura twee keer zo snel.
- **Winnen:** sloop de torens van de bot. Elke toren is een kroon. Val je de koningstoren (in het midden, met het gouden kroontje), dan win je meteen. Na 3 minuten wint wie de meeste kronen heeft; is het gelijk, dan volgt 1 minuut overtime.
- **Na afloop:** je ziet je trofeeën, goud en kist. Klik op **OK** om terug te gaan naar de lobby.

De poppetjes, torens en de arena zijn gebouwd uit simpele Roblox-vormen (bollen, cilinders, blokken) in een vrolijke cartoon-stijl. Later kunnen we ze vervangen door echte 3D-modellen.

## Online 1v1: tegen echte spelers

Klik je op **GEVECHT!**, dan zoekt de game een **echte tegenstander** met ongeveer evenveel trofeeën. Je ziet een zoekscherm met een klokje en een knop **Annuleren**.

- **Zoeken:** eerst mag het verschil in trofeeën klein zijn (100). Elke seconde dat je wacht mag het wat groter worden, tot 1000. Zo vind je snel iemand, maar liefst iemand van jouw niveau.
- **Niemand gevonden?** Na 25 seconden speel je tegen de **bot** (in Studio al na 8 seconden). Zo kun je altijd spelen, ook als er weinig mensen online zijn.
- **Jouw kant is altijd onder:** allebei zie je je eigen torens onderaan in het blauw. De server draait het veld voor de tweede speler gewoon om.
- **Weggaan tijdens een gevecht** telt als verlies (-20). Je tegenstander wint dan meteen (+30 en een kist).
- **Trofeeën en kisten** krijgen allebei de spelers, net als tegen de bot.
- **Andere servers:** zit je tegenstander in een andere Roblox-server, dan gaan jullie samen naar een eigen wedstrijd-server (teleport). Dat werkt alleen in de echte, gepubliceerde game, niet in Studio. In Studio vind je alleen spelers in dezelfde test.
- Alle instellingen (trofee-verschil, wachttijd tot de bot) staan in `src/shared/GameConfig.luau` onder **Matchmaking**. Zet `Enabled` op `false` om altijd meteen tegen de bot te spelen.

### Testen met twee spelers in Studio

1. Zorg dat Rojo verbonden is.
2. Klik bovenin op het tabblad **Test**. Kies bij **Clients and Servers** het getal **2** (2 spelers) en klik op **Start**.
3. Er gaan drie vensters open: één server en twee spelers. Klik in **beide spelervensters** op **GEVECHT!**.
4. Binnen een paar seconden zien jullie "Tegenstander gevonden!" en begint het gevecht. Speel in het ene venster en kijk in het andere: de troepen van de tegenstander komen van boven.
5. Klaar? Klik in het servervenster (of het hoofdvenster van Studio) op **Cleanup** / **Stop**.

### Echt online testen (later, als de game gepubliceerd is)

1. **File > Publish to Roblox** (zet de place op Roblox).
2. **Game Settings > Security**: zet **Enable Studio Access to API Services** aan.
3. Speel de game op de Roblox-site met twee accounts (of met een vriend) in verschillende servers en druk allebei op **GEVECHT!**.

## Vriendengevecht: speel tegen een vriend

Naast de trofeeënbalk staat de blauwe knop **Met vriend**.

- **Code maken:** je krijgt een code van 5 tekens (bijv. `K 7 X Q 2`). Geef die aan je vriend. Met **Uitnodigen** stuur je ook een Roblox-uitnodiging; komt je vriend via die uitnodiging binnen, dan zit de code er al in en begint het gevecht vanzelf.
- **Code invoeren:** tik de code van je vriend in en druk op **Speel**.
- **60 seconden:** komt je vriend niet op tijd, dan verloopt de code. Je kiest dan **Nieuwe code** of **Sluiten**. Je kunt ook altijd eerder op **Annuleren** drukken.
- **Telt niet mee:** geen trofeeën erbij of eraf, geen kist en geen goud. Weggaan tijdens een vriendengevecht kost niets; je vriend wint dan.
- **Andere servers:** zit je vriend in een andere server, dan gaan jullie samen naar een eigen server (alleen in de gepubliceerde game).
- Instellingen (tijd, lengte van de code) staan in `src/shared/GameConfig.luau` onder **FriendBattle**.

**Testen in Studio:** start **Test > Clients and Servers** met 2 spelers. Druk in venster 1 op **Met vriend > Code maken**, typ die code in venster 2 bij **Met vriend** en druk op **Speel**.

## De lobby: trofeeën, arena's, kisten en je deck

Je begint in de **lobby**. Onderin staan drie tabbladen: **Kaarten**, **Gevecht** en **Ranglijst**.

- **Gevecht:** je trofeeën, je arena (tik erop voor alle arena's en hun kaarten), de grote **GEVECHT!**-knop, links de gratis kist (elke 4 uur), rechts de kroonkist (verzamel 10 kronen) en onderin je 4 kistplekken.
- **Trofeeën:** winnen = +30, verliezen = -20. Je zakt nooit terug onder het begin van een arena die je al gehaald hebt. Nieuwe arena's: 300, 600, 1000, 1400 en 1800 trofeeën. Kom je in een nieuwe arena, dan krijg je meteen één van elke nieuwe kaart.
- **Kisten:** elke overwinning geeft een kist uit een vaste, zichtbare volgorde (geen verborgen kansen). Tik op een kist om hem te laten openen (er kan er één tegelijk aftellen), of open hem meteen met gems. Kisten geven kaarten en goud; kisten uit hogere arena's geven meer.
- **Kaarten:** je deck van 8 bovenaan, daaronder je collectie. Tik op een kaart voor info. **Gebruik** zet hem in je deck (tik daarna op de kaart die eruit moet), **Upgrade** maakt hem een level sterker voor kaarten + goud (elk level +10% levens en schade). Upgraden geeft ook ervaring voor je koningslevel; dat maakt je torens sterker.
- **Ranglijst:** de beste spelers op trofeeën.
- **De bot** (als er geen echte tegenstander is) speelt met kaarten uit jouw arena, op jouw gemiddelde level.
- **De bot heeft 3 niveaus**, gekozen op jouw trofeeën. Je ziet het niveau aan zijn naam, bijvoorbeeld "Bot (Normaal)".
  - **Makkelijk** (onder 300 trofeeën): speelt willekeurige kaarten op zijn eigen helft, wacht soms lang en laat aanvallen weleens door.
  - **Normaal** (300 tot 1000): bouwt een aanval met een tank en een schutter erachter, verdedigt met een kaart die past en spaart Aura om te kunnen reageren.
  - **Moeilijk** (vanaf 1000): kiest de beste counter, gebruikt spreuken alleen als ze veel opleveren, valt de andere baan aan als jij al je Aura kwijt bent, zet troepen in het gat van een kapotte toren en onthoudt welke kaarten jij net gespeeld hebt.
  - Testen tegen één niveau? Zet in `src/shared/GameConfig.luau` onder **Bot** `Difficulty` op `"Easy"`, `"Normal"` of `"Hard"` (standaard `"Auto"`). De grenzen staan daar ook (`NormalFrom`, `HardFrom`). Alle getallen per niveau staan in `src/server/BotBrain.luau`.

**In Studio gaan alle wachttijden 60 keer sneller** (een kist van 3 uur duurt 3 minuten), zodat je alles kunt testen. Op Roblox zelf gelden de echte tijden. De getallen (trofeeën, kisten, levels, goud) staan in `src/shared/Progression.luau`.

**Voortgang opslaan:** dat gebeurt automatisch met ProfileStore (`src/server/PlayerData.luau`). In Studio onthoudt hij je voortgang alleen als je **Game Settings > Security > Enable Studio Access to API Services** aanzet; anders begin je na elke Stop opnieuw (handig om te testen).

### Dagelijkse beloning en speeltijd-cadeaus

Links naast de arena op het homescherm staan twee knoppen:

- **Dagelijks:** elke dag één beloning, 7 dagen lang, daarna begint week 2: 50 goud, 5 gems, Snack Box, 120 goud, 10 gems, Golden Lunchbox en op dag 7 een Magic Pizza Box (minstens één epische kaart). Mis je een dag, dan ga je gewoon verder waar je was. De eerste keer per dag dat je in de lobby komt, springt de pop-up vanzelf open.
- **Cadeau:** hoe langer je die dag speelt, hoe meer cadeaus: na 5 min, 15 min, 30 min, 1 uur, 1,5 uur en 2 uur. De knop telt af tot het volgende cadeau.
- Een nieuwe dag begint om middernacht UTC (01:00 in de winter, 02:00 in de zomer in Nederland). Goud wordt meer in hogere arena's. Kisten uit beloningen gaan meteen open.
- De server houdt de tijd en je speeltijd bij; je eigen klok verzetten helpt niet. In Studio duurt een "dag" 24 minuten en een cadeau van 5 minuten 5 seconden.
- Beloningen en tijden aanpassen: `DailyRewards` en `PlaytimeGifts` in `src/shared/Progression.luau`.

**Eenmalig:** upload `assets/ui/ui_atlas_rewards.png` (Asset Manager > Bulk Import), kopieer het **Image-ID** en zet het in `src/client/Hud.luau` bij `Hud.RewardAtlas = "rbxassetid://..."`, of stuur het ID naar Claude. Zonder dat ID werken de knoppen wel, maar zie je de kalender, het cadeau en de knoppen in de pop-ups niet.

### Emotes

Tijdens een gevecht zit links onderin (naast de kaarten) een **emote-knop** (tekstballon). Tik erop (of druk op **E** op pc) en kies een van je 8 emotes: een anime-gezichtje verschijnt in een ballon boven je koningstoren, en je tegenstander ziet hem ook. Daarna moet je **3 seconden** wachten. In het emote-paneel zit rechts een **mute-knop**: dan zie je de emotes van je tegenstander niet meer (tot je de game verlaat). De bot stuurt ook soms een emote terug, of als hij een kroon pakt of verliest.

- Je **emote-deck** kies je onderaan de **Kaarten-pagina**: tik op een emote uit de collectie en daarna op een plek in je deck.
- **16 emotes:** 8 standaard (duim, boos, lachen, huilen, goed gespeeld, wauw, oeps, bedankt), 8 uit de winkel (te koop met gems), plus de 4 emotes per seizoen uit de Aura Pass (die zie je als emoji tot ze een eigen plaatje krijgen).
- Lijst, prijzen en afkoeltijd: `src/shared/Emotes.luau`. Plaatjes tekenen: `node tools/ui_v3/build_atlas_emotes.js --preview` (maakt ook `assets/ui/emotes-preview.png`).

**Eenmalig:** upload `assets/ui/ui_atlas_emotes.png` (Asset Manager > Bulk Import), kopieer het **Image-ID** en zet het in `src/client/Hud.luau` bij `Hud.EmoteAtlas = "rbxassetid://..."`, of stuur het ID naar Claude. Zonder dat ID werken de emotes wel, maar zie je emoji in plaats van de anime-gezichtjes.

### Aura Pass (seizoenspas / battle pass)

Rechts naast de arena staat de knop **Aura Pass** (met een rood bolletje als er beloningen klaarliggen). Ook het tabblad Aura Pass in de winkel opent dit scherm: een pad dat je opzij scrolt, met de gratis rij boven, de premium rij onder en je huidige tier in het midden oplichtend. Tik op een gouden tegel om hem te pakken.

- Een seizoen duurt **30 dagen** en heeft een thema (Sakura Season, Neon Night, Moonlit Shrine, Summer Festival, Frost Temple, Thunder Dojo, daarna weer van voren). Seizoen 1 begon op 1 december 2026. Het volgende seizoen start vanzelf.
- **30 tiers**, elke tier kost 200 XP. XP krijg je door te spelen: winst +40, gelijk +20, verlies +15, +5 per kroon, +40 voor je eerste gevecht van de dag, +30 per dagelijkse missie en +100 per wekelijkse missie. VIP krijgt 25% meer XP uit gevechten. Bij normaal spelen is dat ongeveer 1 tier per dag. Op het eindscherm zie je hoeveel XP je kreeg.
- **Gratis rij**: goud, gems, kaarten en kisten. **Premium rij**: koop je voor **500 gems** of met Robux (`PassProduct`), en geeft alleen vaste beloningen: extra goud en gems, vaste kaarten van het seizoen, 2 skins, 4 emotes en op tier 30 een gegarandeerde legendarische kaart. Niets in de premium rij is willekeurig.
- Met **+1 tier** koop je een tier voor 60 gems. Die knop is verborgen in landen waar betaalde willekeurige items verboden zijn (zoals Nederland en België), omdat de gratis rij kisten bevat. Roblox vertelt de server dat via PolicyService.
- Aan het einde van het seizoen **vervalt** alles wat je niet gepakt hebt, ook premium. Skins en emotes die je wel pakte houd je voor altijd.
- In Studio duurt een seizoen 12 uur en een dag 24 minuten (alles 60x sneller, net als de kisten).
- Aanpassen: alle getallen, thema's en beloningen staan in `src/shared/Season.luau`. Emotes uit de pas kun je in je emote-deck zetten (Kaarten-pagina); skins worden al bewaard maar zijn nog niet te zien in het gevecht.

### Nieuwe kaarten testen

Wil je in Studio een kaart testen die je nog niet hebt? Zet in `src/shared/GameConfig.luau` **TestDeckInStudio** op `true` en zet 8 kaart-Id's in `PlayerDeck`. Dan speel je in Studio met dat deck in plaats van je eigen deck. Het deck van de bot komt uit je arena; `BotDeck` wordt alleen gebruikt als er te weinig kaarten zijn.

Alle 32 kaarten zitten nu in het spel; je vindt ze in kisten en via nieuwe arena's.

- **Gebouwen die troepen maken** (Staplerone, Strega Pasta) en **spreuken die troepen oproepen** (Valigio) zetten extra poppetjes op het veld.
- **Granita** bevriest alles, ook torens. **Zappa Zappa** verdooft heel even.

- **Vliegende troepen** zweven boven het veld en vliegen recht over de rivier. Alleen troepen die lucht raken (zoals Polpo Pizza en Lampadina), torens en spreuken kunnen ze raken.
- **Gebouwen** staan stil, verliezen langzaam levens en verdwijnen na hun tijd. Troepen die alleen gebouwen aanvallen (zoals Scooterino) lopen er ook op af.
- **Blauwe gloed** = verdoofd of bevroren, **paarse gloed** = vertraagd.

### Zelf dingen aanpassen

| Wat | Bestand |
| --- | --- |
| Levens, schade, snelheid en kosten van kaarten | `src/shared/Cards.luau` |
| Speeltijd, Aura-snelheid, torens en het startdeck | `src/shared/GameConfig.luau` |
| Trofeeën, arena's, kisten, kaartlevels en goud | `src/shared/Progression.luau` |
| Dagelijkse beloning en speeltijd-cadeaus (pop-ups) | `src/client/RewardsUI.luau` (regels: `src/server/Progress.luau`) |
| Aura Pass: beloningen, XP, thema's | `src/shared/Season.luau` (scherm: `src/client/BattlePassUI.luau`, regels: `src/server/BattlePass.luau`) |
| De lobby (tabbladen, kisten, deck, ranglijst) | `src/client/LobbyUI.luau`, `DeckPage.luau`, `ChestReveal.luau`, `LobbyArt.luau` |
| Hoe de poppetjes eruitzien | `src/client/CharacterModels.luau` (nieuwe kaarten: `src/client/CardDesigns.luau`) |
| De eigen gimmick ("twist") van een kaart | `src/server/Twists.luau` |
| Kleuren, lettertypes en knoppen van het scherm | `src/client/UIKit.luau` |
| Het scherm tijdens het gevecht (kaarten, Aura, klok, eindscherm) | `src/client/BattleUI.luau` |
| Effecten (projectielen, explosies, schadegetallen) | `src/client/Effects.luau` |
| Licht en kleurfilter | `src/client/SceneLighting.luau` |
| Arena, torens en decoratie | `src/client/ArenaBuilder.luau` |

Sla het bestand op in VS Code terwijl `rojo serve` draait, stop het testen in Studio en druk weer op **Play**.

## De winkel en de Aura Pass

Rechts naast de arena op het homescherm staan twee knoppen: **Winkel** en **Aura Pass**. De **+** naast je goud en gems opent ook de winkel. Alle regels en prijzen staan in `src/shared/Shop.luau`.

- **Dagelijkse deals**: elke dag (01:00 's nachts) zes nieuwe kaartaanbiedingen, de eerste is gratis.
- **Kisten** voor gems, **goud** voor gems, **gems** voor Robux, een eenmalig **starterspakket** en **VIP** (2x goud na winst, kisten 25% sneller, +25% pas-XP).
- **Aura Pass**: zie het stukje Aura Pass hierboven. Premium koop je met Robux (product hieronder) of 500 gems.
- **Nederland en België**: Roblox verbiedt daar betaalde willekeurige items. Die spelers zien in de winkel een *open kist*: precies wat erin zit, vóór ze kopen. Andere spelers zien de kansen.
- **Skins**: de opslag en de winkelplek staan klaar, ze staan op "Binnenkort" tot ze in het gevecht te zien zijn.

### Robux-producten aanmaken (eenmalig, als de game gepubliceerd is)

1. Ga naar [create.roblox.com](https://create.roblox.com) > jouw game > **Monetization** > **Developer Products**.
2. Maak deze producten (naam mag je zelf kiezen, prijs zoals hier):

   | In `Shop.luau` | Prijs |
   |---|---|
   | `Gems1` (80 gems) | 49 |
   | `Gems2` (500 gems) | 249 |
   | `Gems3` (1.200 gems) | 499 |
   | `Gems4` (2.500 gems) | 999 |
   | `Gems5` (6.500 gems) | 2499 |
   | `Gems6` (14.000 gems) | 4999 |
   | `StarterPack` | 99 |
   | `PassProduct` (Aura Pass Premium) | 399 |

3. Kopieer bij elk product het **Product ID** en zet het in `src/shared/Shop.luau` bij `ProductId = 0` van dat product.
4. Ga naar **Monetization** > **Passes**, maak een pas "VIP" voor 299 Robux, zet hem **On Sale** en zet het Pass ID bij `VIP.PassId`.
5. Zet in Studio **Game Settings > Security > Enable Studio Access to API Services** aan.

Zolang een ID nog `0` is, staat er in het echte spel "Binnenkort". **In Studio kun je alles al testen**: kopen geeft het meteen, zonder Robux (nep-aankoop, werkt alleen in Studio).

## UI-plaatjes aanzetten (eenmalig)

De HUD (balken, panelen, kronen, gems, kaartlijst) kan getekende plaatjes gebruiken in plaats van vlakken uit code.
Alle plaatjes zitten samen in één bestand: `assets/ui/ui_atlas.png`. Zolang je dit niet doet, ziet alles eruit zoals eerst.

1. Open je place in Studio en kies bovenin **Window > Asset Manager** (bij oudere versies: View > Asset Manager).
2. Klik in de Asset Manager op het knopje **Bulk Import** (pijltje omhoog) en kies `assets/ui/ui_atlas.png` uit je repo-map.
3. Wacht tot het plaatje in de map **Images** staat. Klik er met rechts op en kies **Copy ID to Clipboard**.
4. Open `src/client/UIAssets.luau` in VS Code en zet het ID tussen de aanhalingstekens:
   `UIAssets.Atlas = "rbxassetid://1234567890"` (jouw getal). Opslaan; Rojo zet het in Studio.

Lukt Bulk Import niet? Upload het plaatje dan op create.roblox.com (Creations > Development Items > Decals of Images).
Laat de UI na het invullen nog vlakken uit code zien en staat er in de Output "[UIAssets] Kon ... niet laden"? Dan heb je
waarschijnlijk het Decal-ID. Plak dat ID in Studio bij een ImageLabel in het veld **Image**: Studio verandert het zelf in het
Image-ID (`rbxassetid://...`). Dat getal zet je in `UIAssets.luau`.

### Tweede plaatje: schildjes, Aura-druppel en kaartlijsten

`assets/ui/ui_atlas2.png` bevat de schildjes bij de hp-balken, de Aura-druppel, de kaartlijsten per zeldzaamheid
en de donkere vlakjes voor de klok en de namen. Upload dit plaatje op dezelfde manier als hierboven. Zet het ID daarna bij
`UIAssets.Atlas2 = "rbxassetid://..."` in `src/client/UIAssets.luau`. Of stuur het ID naar Claude, dan vult Claude het in.

Plaatjes aanpassen: verander `tools/make_ui_atlas.py`, draai `python3 tools/make_ui_atlas.py` en upload het nieuwe bestand opnieuw (nieuw ID).

## Geluid en muziek aanzetten (eenmalig)

Alle geluidseffecten en de muziek zijn **zelf gemaakt** met `tools/audio/generate.py` (pure wiskunde: geen samples of
muziek van anderen, dus geen rechtenproblemen). De bestanden staan in `assets/audio/` (`.ogg`). Waarom ze zo klinken (één toonsoort, muziek in lagen, beloningen op de tel) staat in het document [Geluidsontwerp](https://claude.ai/artifact/AxEi26SSsyrdecxZoHRoD8).
De code staat al klaar: zolang een geluid geen ID heeft, blijft het gewoon stil.

**Status:** alle 77 geluiden (ook de 26 voor de personages uit `tools/audio/creatures.py`) zijn geüpload en de IDs
staan in `src/client/Sounds.luau`. De stappen hieronder heb je alleen nodig voor nieuwe of aangepaste geluiden.

1. Open je place in Studio en kies **Window > Asset Manager**.
2. Klik op **Bulk Import** en selecteer alle `.ogg`-bestanden in `assets/audio/` (Ctrl+A in die map). Gratis, maar Roblox
   keurt audio eerst even goed; dat duurt meestal een paar minuten.
3. Open de map **Audio** in de Asset Manager, selecteer alle nieuwe geluiden, klik met rechts en kies **Insert**.
   Er komen nu Sound-objecten in Workspace met dezelfde namen als de bestanden.
4. Plak deze regel in de **Command Bar** (View > Command Bar) en druk op Enter:

   ```lua
   local t={} for _,s in workspace:GetDescendants() do if s:IsA("Sound") then table.insert(t, s.Name.." = "..s.SoundId) end end table.sort(t) print(table.concat(t,"\n"))
   ```

5. Kopieer wat in de **Output** staat en stuur het naar Claude (of zet elk ID zelf bij `Id = ""` in
   `src/client/Sounds.luau`). Daarna mag je de Sounds in Workspace weer verwijderen.

Volume aanpassen: in `src/client/Sounds.luau` heeft elk geluid een `Volume`. Hoe elke kaart klinkt (zijn stem-zinnetje,
voetstappen, aanloop, klap en materiaal) staat in `src/client/CardSounds.luau`, met uitleg bovenaan. Geluiden aanpassen: verander `tools/audio/sfx.py`, `tools/audio/creatures.py` of `tools/audio/music.py`,
draai `python tools/audio/generate.py` (nodig: Python met numpy en scipy, en ffmpeg) en upload het nieuwe bestand opnieuw.

## Problemen oplossen

| Probleem | Oplossing |
| --- | --- |
| `rokit` wordt niet herkend | Herstart je computer na stap 3. |
| `rojo` wordt niet herkend | Zorg dat de terminal in de map `brainrot-royale` staat en voer `rokit install` opnieuw uit. |
| Geen Rojo-knop in Studio | Sluit Studio, voer `rojo plugin install` uit en open Studio opnieuw. |
| Rojo zegt dat de versies niet passen | Sluit Studio, voer `rojo plugin install` uit en open Studio opnieuw. |
| Connect lukt niet | Kijk of `rojo serve` nog draait in VS Code. Start het opnieuw als het venster dicht is. |
| Windows Firewall vraagt toegang voor rojo | Klik op **Toestaan**. Rojo praat alleen met je eigen pc. |

## Tools in deze repo

- **Rojo** synchroniseert de code naar Studio.
- **Selene** zoekt fouten in de code.
- **StyLua** zet de code netjes op.

De versies staan in `rokit.toml`. Rokit installeert ze met `rokit install`.
