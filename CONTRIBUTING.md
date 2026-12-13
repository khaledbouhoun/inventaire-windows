# Contributing

Thanks for your interest in improving **Gestion Inventaire — Windows**.

> This repository does not have an open-source license yet. Please contact the
> maintainer before investing significant time in a contribution.

## Development setup

1. **Fork** the repository on GitHub and clone your fork:
   ```bash
   git clone https://github.com/<your-username>/Gestion-Inventaire-window.git
   cd Gestion-Inventaire-window
   ```
2. Install the [prerequisites](README.md#prerequisites) (Flutter stable, Visual Studio 2022 C++ workload) and run `flutter doctor`.
3. Install dependencies: `flutter pub get`
4. Create your local API key file from the template and fill it in:
   ```bash
   cp config/env.example.json config/env.json
   ```
5. If you work against a local backend, run `.\set-client.ps1 -Server http://127.0.0.1:8000/api -ApiKey XXXX -NoBuild` (writes the git-ignored `config/env.json`).
6. Run: `flutter run -d windows --dart-define-from-file=config/env.json` (or <kbd>F5</kbd> in VS Code).

## Branches

Branch from `main` using a short, prefixed name:

| Prefix | Use |
| --- | --- |
| `feat/` | New feature |
| `fix/` | Bug fix |
| `refactor/` | Internal change without behaviour change |
| `docs/` | Documentation only |
| `chore/`, `ci/`, `build/` | Tooling, CI, packaging |

## Commit messages

Use [Conventional Commits](https://www.conventionalcommits.org/), as the existing history does:

```text
feat(import): add CSV column mapping preview
fix(security): stop logging user passwords on update
docs: add architecture guide
```

## Coding conventions

- Follow the lints in `analysis_options.yaml` (`flutter_lints`). `flutter analyze` must report **no errors or warnings**.
- Format with `dart format` using the project's existing line length (about 120 characters).
- Respect the layering described in [ARCHITECTURE.md](ARCHITECTURE.md):
  views only talk to controllers; controllers own HTTP calls through `Crud`; models only map and compute data.
- Add new endpoints to `lib/constant/linkapi.dart`, never inline URLs.
- Keep UI text in French, consistent with the rest of the app.
- Never log secrets, passwords or full response bodies containing personal data.
- Reuse the widgets in `lib/widgets/` (data table, page header, KPI cards, dialogs) for new pages.

## Tests

```bash
flutter analyze
flutter test
```

Add or update tests in `test/` for model or parsing logic you change.

## Pull requests

1. Rebase on the latest `main`.
2. Make sure analysis and tests pass locally; CI runs the same checks and a Windows release build.
3. Add an entry under **Unreleased** in [CHANGELOG.md](CHANGELOG.md).
4. Open a pull request using the template, describe the change and include screenshots for UI changes (with non-sensitive data).

## Reporting security issues

Do **not** open a public issue — see [SECURITY.md](SECURITY.md).
