# ui_sim: het homescherm bekijken zonder Roblox Studio

Draait de echte `src/client/HomeScreen.luau` (met `Hud`, `Chunky`, de atlassen en `src/shared`) in de
losse Luau-CLI tegen een kleine Roblox-nabootsing (`mock.luau`), schrijft de GUI-boom weg als JSON en
tekent die met HTML + Playwright tot een PNG. Handig om indeling en kleuren te controleren voor je in
Studio test.

```
LUAU=/pad/naar/luau tools/ui_sim/run.sh mix 960
```

- Scenario's staan in `scen_*.luau` (wat er klaarligt, welke kisten in de vakken).
- De hoogte is die van het scherm bij 540 breed (960 = 9:16, 1170 = lange telefoon).
- Niet nagebootst: 3D-held (ViewportFrame, getekend als stippelvak), blaadjes, animaties en de
  verschuiving van de glansstreep. Alleen `client/Audio`, `CharacterModels`, `Petals` en `ProfileClient`
  zijn vervangen door stubs (`stubs.luau`).

## Kaartdetail-popup

`tools/ui_sim/run.sh card_ready 960` (ook `card_epic`, `card_locked`) draait de echte
`src/client/CardPopup.luau` met een voorbeeldkaart (`scen_card_*.luau`). TextLabels (beschrijving,
sterren, stat-tekens) worden met een gewoon lettertype benaderd; in Roblox is dat FredokaOne/GothamBlack.
