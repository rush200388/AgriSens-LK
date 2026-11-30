# AgriSense LK

AI-powered crop health and smart farming assistant. This is the existing integrated academic prototype, with Flutter, Spring Boot, PostgreSQL and four crop-specific TensorFlow/Keras models served by FastAPI.

## Layout

- `mobile/`: Flutter app; farmer UI, accounts, farm state, guidance and notifications.
- `backend/`: Spring Boot Java REST API, JDBC and PostgreSQL schema.
- `ai/`: training and inference code, labels and metrics.
- `tests/`: local integration evaluation and manual test checklist.
- `docs/`: system diagrams and recorded evaluation evidence.
- `scripts/`: backend startup helper.

## Run locally on Windows

1. Install Java 21, Flutter with Android SDK, PostgreSQL and a TensorFlow-compatible Python environment. Make a local database named `agrisense_db`.
2. Create a virtual environment inside `ai/` (for example, with Python 3.12). Install `requirements.txt` and `datasets` for training. Restore the existing trained artifacts (see below).
3. In the AI directory start:
   ` .\.venv\Scripts\python.exe -m uvicorn server_multicrop:app --host 127.0.0.1 --port 8000 --ws none `
4. From repository root, use PowerShell:
   `powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\start_backend.ps1 -BackendPath "$(Join-Path (Get-Location) 'backend')"`
   Enter your own local database password when prompted. Create a local fictional officer account only if necessary.
5. In `mobile/`, use `flutter pub get` and `flutter build apk --debug`. Install the generated APK in your emulator. Configure the actual private backend address that works for your emulator. Standard Android emulator host loopback is 10.0.2.2; other emulators may differ.
6. Check AI at http://127.0.0.1:8000/health and backend at http://127.0.0.1:8080/api/health before opening the app.

### Trained models

Weights and raw datasets are intentionally not in Git. Obtain the approved current files privately from the team, or train using the scripts and original dataset documentation. Keep:

- `ai/tomato_v2.keras` and `ai/labels_v2.json`
- `ai/multi_models/{potato,rice,chilli}/model.keras`, `labels.json`, `metrics.json` per crop

The service needs the corresponding weights to predict. Do not invent missing weights or results. Keep large binaries outside ordinary Git or use a team-approved Git LFS arrangement and obey dataset licensing.

## Test

From repo root (while services run), using the AI venv:
` .\ai\.venv\Scripts\python.exe .\tests\final_evaluation.py --ai-dir .\ai `

The optional `--with-test-accounts` flag creates synthetic new farmer accounts and records in the local DB; use only an authorised development DB. See the manual checklist. The existing evidence reflects the 27 November 2026 local evaluation; new observations must be recorded with their actual dates and outcomes.

Reported held-out source image results are not independent field validation. Local HTTP is for the academic prototype. Do not expose it publicly or use actual farmers' personal information.
