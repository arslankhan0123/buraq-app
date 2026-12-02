# Buraq Mobile (Flutter)

Flutter client for the Buraq mobile API (`docs/API.md` in the backend project).

## Features (all 12 endpoints)
| Endpoint | Where in the app |
|---|---|
| `POST /login`, `POST /logout` | Login screen, Profile → Sign out / Sign out from all devices |
| `GET/PUT /profile`, `PUT /profile/password` | Profile tab |
| `GET /companies`, `GET /companies/{id}` | Companies tab + company detail (with its sites) |
| `GET /sites`, `GET /sites/{id}` | Sites tab + site detail |
| `POST /location`, `POST /location/batch`, `GET /location/latest` | Duty tab: ping every 15 s, offline queue uploaded in batches of 200 |

JWT/Bearer token is kept in secure storage; the session survives app restarts. A 401 signs the user out automatically.

## Setup
1. Install Flutter, then in this folder run `powershell -ExecutionPolicy Bypass -File .\setup.ps1`
   (creates `android/` + `ios/` and adds location/internet permissions and http:// support).
2. Start the backend so the phone can reach it: `php artisan serve --host=0.0.0.0 --port=8000`
3. `flutter run`

## Server address
* Android emulator: `http://10.0.2.2:8000` (default; `127.0.0.1` would point to the phone itself)
* iOS simulator: `http://127.0.0.1:8000`
* Real phone on the same Wi-Fi: `http://<PC-IP>:8000` (allow port 8000 in Windows Firewall)

Change it any time on the login screen → "Server".
