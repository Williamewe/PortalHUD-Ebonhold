# PortalHUD

A free, public addon that makes portal farming easier: a FarmHud-style radar for **Demonic Portals** on Project Ebonhold (WoW 3.3.5a).

The game's own map pins only show portals you have found within 60 yards. PortalHUD uses the portal spots the client already has, plus the live open/closed state the server already sends, to show where the nearest open portals are on your continent.

IF you find a feature missing or wanted, either message me in-game (Derplaurd), on discord (ramabamabam), or create a PR and I'll look into it.

## Features

- A see-through radar in the middle of the screen. Clicks pass through it, and it turns with your facing.
- Your **5 nearest open portals**, with their distance. Portals beyond the radar's range sit on its rim.
- The nearest **closed** portal within range, with a timer until it reopens.
- A line under the radar with the nearest open portal's distance, compass direction and zone.
- A zone guide that ranks zones for your level by portal count and how far apart the portals are.
- A key binding to show and hide the radar. Set it under Interface → AddOns → PortalHUD (`/phud options`), or under Key Bindings → PortalHUD.
- A minimap button: left-click toggles the radar, right-click prints the nearest portals in chat, shift-click opens the zone guide.

## Install

1. Download this repository (Code → Download ZIP).
2. Extract it into `Interface\AddOns\` and make sure the folder is named `PortalHUD`.
3. Restart the game or type `/reload`.

## Commands

| Command | What it does |
|---|---|
| `/phud` | Show or hide the radar |
| `/phud options` | Open the settings, where you set the show/hide key |
| `/phud list [n]` | Print the nearest open portals in chat, with map coordinates |
| `/phud zones` | Open the zone guide for your level |
| `/phud refresh` | Ask the server for this map's portal list again |
| `/phud pins <n>` | How many open portals to draw (default 5) |
| `/phud closed <n>` | How many closed portals to draw (default 1, 0 hides them) |
| `/phud range <yards>` | Radar range (default 600) |
| `/phud size <px>` | Radar size (default 380) |
| `/phud alpha <0-1>` | Radar opacity |
| `/phud rotate` | Switch between turning with you and north-up |

## How it works

- Portal spots come from `ProjectEbonhold.PortalData`, which ships with the Project Ebonhold client addon.
- Open and closed state comes from addon messages the server already sends to your client (prefix `AAM0x9`, events 1294–1297). PortalHUD only listens. The one thing it sends is the game's own "send me the portal list" request.
- `Zones.lua` holds zone rectangles taken from `WorldMapArea.dbc`, so your position can be turned into world coordinates in any zone.

If a server patch changes those message ids or the `PortalData` format, the addon will need updating.

## License

MIT. See [LICENSE](LICENSE).
