# Brainrot Royale

Een real-time 1v1 torengevecht op Roblox met eigen brainrot-karakters. De resource heet **Aura**.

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

## Fase 1: gevecht tegen de bot

Druk in Studio op **Play** (met Rojo verbonden). Je ziet van bovenaf een arena met gras, een rivier en twee bruggen. Jij bent **blauw** (onder), de bot is **rood** (boven). Na het aftellen (3, 2, 1, Vechten!) begint het gevecht.

- **Kaart spelen:** tik of klik onderin op een kaart. Er verschijnt een groen vlak: daar mag je neerzetten. Tik of klik daarna op de arena. Op pc kun je ook de toetsen **1** tot **4** gebruiken en **Esc** om te annuleren.
- **Aura:** de paarse balk onderin. Elke kaart kost Aura (het paarse rondje op de kaart). Je hebt er maximaal 10. In de laatste minuut laadt Aura twee keer zo snel.
- **Winnen:** sloop de torens van de bot. Elke toren is een kroon. Val je de koningstoren (in het midden, met het gouden kroontje), dan win je meteen. Na 3 minuten wint wie de meeste kronen heeft; is het gelijk, dan volgt 1 minuut overtime.
- **Opnieuw:** na afloop klik je op **Opnieuw spelen**.

De poppetjes, torens en de arena zijn gebouwd uit simpele Roblox-vormen (bollen, cilinders, blokken) in een vrolijke cartoon-stijl. Later kunnen we ze vervangen door echte 3D-modellen.

### Nieuwe kaarten testen

Er is nog geen kaartencollectie. Welke 8 kaarten jij krijgt, staat in `PlayerDeck` in `src/shared/GameConfig.luau`; het deck van de bot staat eronder in `BotDeck`. Zet er de Id's van kaarten uit `src/shared/Cards.luau` in. Alle 32 kaarten zitten er nu in. Jij speelt met 8 kaarten uit arena 2 en 3 (zoals Forkaroni, Staplerone, Fiammo en Valigio), de bot met 8 kaarten uit arena 4 t/m 6 (zoals Donutino, Mozzaloon, Armadio Armato en Sir Carrello). Zo zie je in één gevecht 16 nieuwe kaarten. Wil je de andere zien? Ruil dan Id's in de twee lijstjes.

- **Gebouwen die troepen maken** (Staplerone, Strega Pasta) en **spreuken die troepen oproepen** (Valigio) zetten extra poppetjes op het veld.
- **Granita** bevriest alles, ook torens. **Zappa Zappa** verdooft heel even.

- **Vliegende troepen** zweven boven het veld en vliegen recht over de rivier. Alleen troepen die lucht raken (zoals Polpo Pizza en Lampadina), torens en spreuken kunnen ze raken.
- **Gebouwen** staan stil, verliezen langzaam levens en verdwijnen na hun tijd. Troepen die alleen gebouwen aanvallen (zoals Scooterino) lopen er ook op af.
- **Blauwe gloed** = verdoofd of bevroren, **paarse gloed** = vertraagd.

### Zelf dingen aanpassen

| Wat | Bestand |
| --- | --- |
| Levens, schade, snelheid en kosten van kaarten | `src/shared/Cards.luau` |
| Speeltijd, Aura-snelheid, torens en je deck | `src/shared/GameConfig.luau` |
| Hoe de poppetjes eruitzien | `src/client/CharacterModels.luau` (nieuwe kaarten: `src/client/CardDesigns.luau`) |
| De eigen gimmick ("twist") van een kaart | `src/server/Twists.luau` |
| Kleuren, lettertypes en knoppen van het scherm | `src/client/UIKit.luau` |
| Het scherm tijdens het gevecht (kaarten, Aura, klok, eindscherm) | `src/client/BattleUI.luau` |
| Effecten (projectielen, explosies, schadegetallen) | `src/client/Effects.luau` |
| Licht en kleurfilter | `src/client/SceneLighting.luau` |
| Arena, torens en decoratie | `src/client/ArenaBuilder.luau` |

Sla het bestand op in VS Code terwijl `rojo serve` draait, stop het testen in Studio en druk weer op **Play**.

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
muziek van anderen, dus geen rechtenproblemen). De bestanden staan in `assets/audio/` (42 stuks, `.ogg`).
De code staat al klaar: zolang een geluid geen ID heeft, blijft het gewoon stil.

**Status:** alle 42 geluiden zijn al geüpload en de IDs staan in `src/client/Sounds.luau`. De stappen hieronder heb je
alleen nodig voor nieuwe of aangepaste geluiden.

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

Volume aanpassen: in `src/client/Sounds.luau` heeft elk geluid een `Volume`. Welk geluid een kaart maakt staat in
`src/client/BattleAudio.luau` (`CARD_SOUNDS`). Geluiden aanpassen: verander `tools/audio/sfx.py` of `tools/audio/music.py`,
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
