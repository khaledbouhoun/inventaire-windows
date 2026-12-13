<div align="center">

<img src="assets/softel_logo.PNG" alt="Softel logo" height="72" />

# Gestion Inventaire — Windows

**Desktop back-office for running and reconciling physical stock counts.**

![Flutter](https://img.shields.io/badge/Flutter-Windows-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-%5E3.9-0175C2?logo=dart&logoColor=white)
![State](https://img.shields.io/badge/state-GetX-8A2BE2)
![CI](https://github.com/khaledbouhoun/Gestion-Inventaire-window/actions/workflows/ci.yml/badge.svg)

</div>

---

## Overview

Physical inventories are usually counted **twice** — two independent passes
(*pointages*) by different people — and then compared to find discrepancies.
Doing this on paper or in loose spreadsheets is slow and error-prone.

**Gestion Inventaire — Windows** is the supervisor's desktop application for that
process. It connects to a Laravel REST API (the same backend that receives the counts)
and lets an administrator:

- manage the product catalogue, storage locations, counting passes and users;
- follow every count entered in the field, filtered by location, user, pass and date;
- compare pass 1 against pass 2 per product and location to spot discrepancies;
- import products from Excel/CSV, print QR labels, and export any table to Excel.

The user interface is in **French**.

## Key features

| Module | Page | What it does |
| --- | --- | --- |
| **Inventaire** | `InvontairePage` | Lists every count line (product, location, pass, user, quantity, date). Server-side filters by location, user, pass and date range. Quantities can be arithmetic expressions (e.g. `12*4+3`) evaluated on the client. |
| **État Inventaire** | `InvontaireFilteringPage` | Groups counts by product × location and shows pass 1 total, pass 2 total and the absolute difference. |
| **Articles** | `ProductPage` | Paginated product catalogue with search, deletion, QR preview, single 50 × 30 mm label printing and product import. |
| **Import** | `UploadPage` | Drag-and-drop or pick an `.xlsx` / `.csv` file. CSV files get a preview and a column-mapping step (code, designation, quantity). The server reports imported, skipped and failed rows. |
| **Étiquettes** | `GestqrPage` | History of generated QR labels, filterable by location, user and date. |
| **Emplacements** | `LemplacementPage` | Create, rename and delete storage locations. |
| **Pointages** | `PointagePage` | Create, rename and delete counting passes. |
| **Utilisateurs** | `UserPage` | List, create and edit users and their assigned pass/location. (Deletion is not yet supported by the API.) |
| **Paramètres** | `SettingsPage` | Per-table Excel export preferences (sheet name, file prefix, visible columns) and default CSV import column names, saved locally. |

Every data table supports row selection and **Excel export** of either the
selection or the filtered view.

> **Screenshots** — not yet included. See [Recommended screenshots](#recommended-screenshots).

## Technology stack

| Concern | Choice |
| --- | --- |
| UI framework | [Flutter](https://flutter.dev) (Windows desktop target), Material 3 |
| Language | Dart `^3.9.2` |
| State management, DI, navigation | [GetX](https://pub.dev/packages/get) |
| HTTP | [`http`](https://pub.dev/packages/http) |
| Local preferences | [`shared_preferences`](https://pub.dev/packages/shared_preferences) |
| Excel / CSV | [`excel`](https://pub.dev/packages/excel), [`csv`](https://pub.dev/packages/csv), [`file_picker`](https://pub.dev/packages/file_picker), [`desktop_drop`](https://pub.dev/packages/desktop_drop) |
| QR & printing | [`qr_flutter`](https://pub.dev/packages/qr_flutter), [`pdf`](https://pub.dev/packages/pdf), [`printing`](https://pub.dev/packages/printing) |
| Expression evaluation | [`math_expressions`](https://pub.dev/packages/math_expressions) |
| Backend | Laravel REST API (separate repository) |
| Installer | [Inno Setup 6](https://jrsoftware.org/isinfo.php) |

## Architecture at a glance

```mermaid
flowchart LR
    V[Views<br/>lib/view] -->|Obx / Get.find| C[GetX controllers<br/>lib/controllers]
    C --> M[Models<br/>lib/model]
    C --> H[Crud HTTP client<br/>lib/class/crud.dart]
    H -->|HTTPS + X-API-KEY| API[(Laravel API)]
    C --> P[(SharedPreferences)]
    C --> X[Excel / PDF / Printer]
```

A single-window app: `HomePage` hosts a collapsible sidebar and a `PageView`;
each page is backed by a permanent GetX controller registered at start-up.
See **[ARCHITECTURE.md](ARCHITECTURE.md)** for layers, data flow, the API
contract and design decisions.

## Project structure

```text
lib/
├── main.dart            # Entry point, dependency bindings, GetMaterialApp
├── class/               # Crud HTTP client, request status helpers
├── constant/            # API endpoints (linkapi.dart), colours, theme
├── controllers/         # One GetX controller per module + Home & Settings
├── functions/           # Excel export, snackbars, dialogs
├── model/               # Data classes mapped from API JSON
├── view/                # One page per module
└── widgets/             # Reusable UI: data table, KPI cards, badges, dialogs
test/                    # Unit tests
installer/installer.iss  # Inno Setup script for the Windows installer
config/env.example.json  # Template for the local API key file
docs/dev-notes/          # Historical module notes
```

## Getting started

### Prerequisites

- **Windows 10/11 (x64)**
- **Flutter SDK** (stable channel) with Dart `>= 3.9.2` — `flutter doctor` must show the Windows toolchain as OK
- **Visual Studio 2022** with the *Desktop development with C++* workload
- Access to a running instance of the inventory **Laravel API** and its API key
- *(optional)* **Inno Setup 6** to build the installer

### 1. Clone and install dependencies

```bash
git clone https://github.com/khaledbouhoun/Gestion-Inventaire-window.git
cd Gestion-Inventaire-window
flutter pub get
```

### 2. Choose the client (server + API key)

Neither the server nor the API key is in the source. Both are injected at
compile time from `config/env.json` (git-ignored) with
`--dart-define-from-file`, using the same keys as the Android app:

```json
{
  "API_BASE_URL": "https://wiffak.softel.dz/api",
  "API_KEY": "the APP_API_KEY of that client's Laravel .env"
}
```

One command writes it and builds the app (PowerShell, in this folder):

```powershell
.\set-client.ps1 -Client wiffak -Server https://wiffak.softel.dz/api -ApiKey XXXX   # first time: saved in clients\wiffak.json (git-ignored)
.\set-client.ps1 -Client wiffak                                                     # next times
.\set-client.ps1 -Client wiffak -NoBuild                                            # only switch the config
.\set-client.ps1                                                                    # show the current server and the saved clients
```

It checks that the server accepts the key (`GET /api/test`), writes
`config/env.json`, runs `flutter build windows --release` and keeps a copy of
the Release folder in `build\clients\<client>\`.

Empty `API_BASE_URL` means `https://inventaire.zakawatt.com/api`. Without
`API_KEY` the app starts, but every request is rejected with **401**.

### 3. Local backend

For a local backend, give it as the server:
`.\set-client.ps1 -Server http://127.0.0.1:8000/api -ApiKey XXXX -NoBuild`.

### 4. Run

```bash
flutter run -d windows --dart-define-from-file=config/env.json
```

In VS Code, the included launch configuration (`.vscode/launch.json`) already
passes this flag — just press <kbd>F5</kbd>.

> The app checks connectivity by resolving `google.com` before each request; a
> machine without general internet access is treated as offline.

## Testing and quality checks

```bash
flutter analyze   # static analysis (flutter_lints)
flutter test      # unit tests in test/
```

The tests cover the data layer: quantity parsing and formatting, JSON mapping,
expression evaluation and the pass 1 / pass 2 reconciliation. The same checks,
plus a Windows release compile, run on every push and pull request through
[GitHub Actions](.github/workflows/ci.yml).

## Building and distributing

```bash
# 1. Release build (the API key flag is REQUIRED)
flutter build windows --release --dart-define-from-file=config/env.json

# 2. Package as a Windows installer
"C:\Program Files (x86)\Inno Setup 6\ISCC.exe" installer\installer.iss
```

The build lands in `build\windows\x64\runner\Release\` and the installer in
`installer\output\Inventaire_Setup_<version>.exe` (git-ignored). The installer
is French-language, lets the user choose the install folder, and can create a
desktop shortcut. Update `AppVersion` in `installer/installer.iss` together with
`version` in `pubspec.yaml` when releasing.

## Security

- The API key is compiled into the executable. Treat each installer as
  sensitive and distribute it only to trusted machines; rotate the key on the
  server if an installer leaks.
- All traffic to the production API uses HTTPS.
- There is no per-user login in the desktop app: anyone who can open it has
  administrator access to the data the API exposes.

See [SECURITY.md](SECURITY.md) for how to report a vulnerability.

## Documentation

| Document | Contents |
| --- | --- |
| [ARCHITECTURE.md](ARCHITECTURE.md) | Layers, modules, data flow, API endpoints, design decisions |
| [CONTRIBUTING.md](CONTRIBUTING.md) | Development workflow, conventions, pull requests |
| [CHANGELOG.md](CHANGELOG.md) | Notable changes |
| [SECURITY.md](SECURITY.md) | Vulnerability reporting and security practices |

## Recommended screenshots

To be captured from a release build with non-sensitive demo data and saved in
`docs/screenshots/`:

| File | Screen |
| --- | --- |
| `inventaire.png` | Inventaire page with filters applied |
| `etat-inventaire.png` | État Inventaire showing pass 1 / pass 2 differences |
| `articles.png` | Articles page with the QR preview |
| `import-csv.png` | CSV import with column mapping preview |
| `parametres.png` | Paramètres (export settings) |

## License

No license has been chosen yet. Until one is added, the code is **all rights
reserved** by the author and may not be reused without permission.

## Author

Developed by **Khaled Bouhoun** — [@khaledbouhoun](https://github.com/khaledbouhoun).
