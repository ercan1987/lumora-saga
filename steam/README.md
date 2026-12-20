# Steam-Build vorbereiten

1. Steamworks-Partnerkonto anlegen, App anlegen (Steam Direct), App-ID in `steam_appid.txt` eintragen
   (480 = Valves Test-App „Spacewar“, nur zum Testen).
2. GodotSteam als GDExtension in `addons/godotsteam` installieren (passend zu Godot 4.8).
3. Exportieren mit den Presets „Windows (Steam)“ und „Linux (Steam)“ – sie setzen das Feature
   `steam_release` (blendet Cheats/Testwerkzeuge aus).
4. Errungenschaften in Steamworks mit denselben IDs anlegen wie in `scripts/steam.gd` (ACH).
5. Builds per SteamPipe (steamcmd) hochladen, Store-Seite, Trailer, Screenshots, Altersfreigabe.
