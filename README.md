Team 7
Member: 
 - Eng Vathana
 - Kim Sambath
 - Rath Socheata
 - Nhep Thavyrath
 - Touch Daravatey 


# MITT

MITT consists of a Flutter mobile app for pet owners, a Flutter web portal for store owners and admins, and a Dart REST API backed by MySQL.

## Run MITT on your computer

These commands use Windows PowerShell. Install Git, MySQL 8 Server with its command-line client, and a Flutter SDK that includes Dart 3.13.5 or a later 3.x release. To run the mobile app, also install Android Studio and set up an Android emulator. Run `flutter doctor` to check your Flutter and Android setup.

### 1. Get the source code

```powershell
git clone https://github.com/EngVathana/Project_Management_Project--MITT.git
cd Project_Management_Project--MITT
```

If you already downloaded the source, open PowerShell in the folder containing this README and `pubspec.yaml`.

### 2. Create the local database

Start MySQL, then sign in with a MySQL administrator account. The example uses `root`.

```powershell
mysql -u root -p
```

At the `mysql>` prompt, replace `ReplaceWithYourDatabasePassword` with a password you choose and run:

```sql
CREATE DATABASE mitt_dev CHARACTER SET utf8mb4;
CREATE USER 'mitt_app'@'127.0.0.1' IDENTIFIED BY 'ReplaceWithYourDatabasePassword';
GRANT ALL PRIVILEGES ON mitt_dev.* TO 'mitt_app'@'127.0.0.1';
EXIT;
```

Back in PowerShell, copy the configuration template and open the copy:

```powershell
Copy-Item backend/.env.example backend/.env.local
notepad backend/.env.local
```

Set `DB_PASSWORD` to the password you chose for `mitt_app` and save the file. The template already sets `DB_HOST=127.0.0.1`, `DB_PORT=3306`, `DB_NAME=mitt_dev`, and `DB_USER=mitt_app`. Adjust these values if your MySQL setup differs. Remote MySQL connections require `DB_TLS=true`.

### 3. Build the web portal and set up the backend

```powershell
flutter pub get
flutter build web --no-tree-shake-icons --target lib/main_portal.dart
```

From the same PowerShell window, change to the `backend` folder and apply the database migrations:

```powershell
cd backend
dart pub get
dart run bin/server.dart migrate
```

Create an administrator once for the new database. Enter a valid phone number and a password with at least 8 characters and at most 72 UTF-8 bytes. Save them for signing in to the portal.

```powershell
$env:MITT_ADMIN_PHONE = Read-Host 'Administrator phone number'
$env:MITT_ADMIN_PASSWORD = [System.Net.NetworkCredential]::new('', (Read-Host 'Administrator password' -AsSecureString)).Password
dart run bin/server.dart create-admin
Remove-Item Env:MITT_ADMIN_PHONE, Env:MITT_ADMIN_PASSWORD
```

### 4. Start the server and open the portal

From `backend`, run:

```powershell
dart run bin/server.dart
```

Keep that terminal open. Open [the management portal](http://127.0.0.1:8080/) in your browser and sign in with the administrator account you created. To try store approval, register a store-owner account, upload a license, then sign in as an administrator to review it. You can check that the API is responding at [the health endpoint](http://127.0.0.1:8080/api/v1/health).

### 5. Run the mobile app (optional)

Start an Android emulator from Android Studio. With the backend still running, open a second PowerShell window in the project folder and run:

```powershell
flutter devices
flutter run -t lib/main.dart --dart-define=MITT_API_URL=http://10.0.2.2:8080/api/v1
```

For a physical Android device on the same network, set `MITT_HOST=0.0.0.0` in `backend/.env.local`, restart the backend, and replace `10.0.2.2` with the computer's LAN IP address. Allow inbound TCP port 8080 on your private network if the firewall blocks the connection.

The local HTTP setup is for development. For deployment, serve the API and portal over HTTPS, enable secure cookies, and set `MITT_ORIGIN` to the portal origin if a reverse proxy changes the origin seen by the Dart server. Uploaded files live outside the portal's public directory. Back up the uploads directory along with MySQL.

## Architecture

- `lib/app/` contains the Flutter shell, theme, and shared widgets.
- `lib/features/` contains auth, shopper, store-owner, and admin views and their data access code.
- `lib/core/` contains the HTTP client and browser file picker.
- `backend/lib/src/http/` validates HTTP requests and maps responses.
- `backend/lib/src/modules/` enforces account, catalog, inventory, and order rules.
- `backend/lib/src/infrastructure/` manages the MySQL pool and versioned migrations.
- `backend/migrations/mysql/` contains the MySQL schema. This replaces the old PostgreSQL migration.

The API owns permissions, stock counts, prices at checkout, and transitions. Checkout saves a single-store order without deducting inventory. Confirmation locks the order and inventory rows and commits status, deductions, and stock movements together. A failed confirmation leaves every line unchanged.

## Validation and tests

From the Flutter project folder:

```powershell
flutter analyze
flutter test
```

From the backend folder:

```powershell
dart analyze
dart test
```

Backend integration tests read `backend/.env.test` when launched from `backend/` and require the separate `mitt_test` schema. They apply the migrations and use real HTTP requests and SQL assertions for preconditions and postconditions. Coverage includes pending-store restrictions, private license access, stock initialization, checkout idempotency, shortage rollback, concurrent last-unit confirmation, ownership checks, password changes, bans, and cookie-origin validation.

The Flutter live API test can also be run on a configured test device. Start a test API with `MITT_CONFIG=.env.test`, a different port, and a separate `MITT_FILE_DIR`; then pass its address as `MITT_TEST_API_URL` when running `integration_test/live_api_test.dart`.

Flutter plugin setup on Windows may require Developer Mode to create native desktop symlinks. After dependencies have resolved, `--no-pub` allows the web build and Flutter tests to reuse the existing package configuration. The web portal uses the JavaScript Flutter build.
