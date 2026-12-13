# Local build guide — Windows back-office

A Windows build can only be made on Windows (Visual Studio 2022 with the
"Desktop development with C++" workload, Windows 10/11 SDK). `flutter doctor -v`
must show no issue for "Visual Studio".

## Configuration (never committed)

Fastest: `.\set-client.ps1 -Client wiffak -Server https://wiffak.softel.dz/api -ApiKey XXXX`
writes `config\env.json` and builds (see README, step 2). By hand:

```powershell
copy config\env.example.json config\env.json
# edit: "API_BASE_URL" = the client's server, "API_KEY" = the APP_API_KEY of its Laravel server
git check-ignore config\env.json     # must print config/env.json
```

## Test and build

```powershell
git clone -b claude/zealous-mendel-y1wava https://github.com/khaledbouhoun/Gestion-Inventaire-window windows-app
cd windows-app
flutter pub get
flutter analyze        # expected: hints only (avoid_print, deprecated_member_use), no error/warning
flutter test           # expected: All tests passed (12)
flutter build windows --release --dart-define-from-file=config/env.json
```

Or reuse the existing key file without copying it:
`flutter build windows --release --dart-define-from-file=C:\Projects\inventaire\invontaire_win\config\env.json`

Output: `build\windows\x64\runner\Release\`. **Keep the whole folder**: the
`.exe`, every `.dll` beside it (Flutter engine and plugins) and the `data\`
folder (`app.so`, `icudtl.dat`, `flutter_assets\`). The `.exe` alone does not
start. Before replacing an installed version, keep a copy of the previous
folder or installer.

Optional installer (Inno Setup 6):

```powershell
& "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" installer\installer.iss
# -> installer\output\Inventaire_Setup_<version>.exe
```

## After installing

Sign in with an account that has the `admin` role
(`php artisan inventory:set-role <name> admin` on the server). Check: lists,
CSV import, deleting and restoring an inventory line, and that deleting a product / emplacement / round
still in use is refused with the French explanation.
