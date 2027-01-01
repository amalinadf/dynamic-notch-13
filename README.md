# DynamicNotch 13

Proyek iseng (*for-fun*) bikin UI & animasi ala **Dynamic Island** yang dikalibrasi khusus untuk **notch fisik iPhone 13** (`390×844 pt`, notch `~162×32 pt`).

🌐 **Live Demo (PWA):** https://voluble-alpaca-874c40.netlify.app

## Isi Repository

| File / Folder | Deskripsi |
| --- | --- |
| [`pwa/`](./pwa) | Full-screen **iOS PWA** (siap *Add to Home Screen* & jalan *offline* via Service Worker). |
| [`dynamic-island-sim.html`](./dynamic-island-sim.html) | Simulator interaktif dengan frame iPhone 13 & readout ukuran SwiftUI secara *live*. |
| [`DynamicNotch.swift`](./DynamicNotch.swift) | Implementasi **SwiftUI** single-file (iOS 15+) dengan custom concave-ear `DynamicNotchShape`. |

## Fitur Utama

- **6 Mode Interaktif:** `Idle`, `Music`, `Timer`, `Call`, `Charging`, dan `AirPods`.
- **ListenBrainz Now Playing (PWA):** Tanpa API key, tanpa OAuth, dan bebas error `403`. Masukkan username ListenBrainz publik (disimpan lokal di `localStorage`) — otomatis polling `/playing-now` dengan fallback ke `/listens?count=1`, memakai `track_name`, `artist_name`, `additional_info.duration_ms`, serta tombol **Buka Spotify** dari `additional_info.origin_url`.
- **Musik Asli (PWA):** Pilih file audio lokal (`MP3`/`M4A`/`WAV`) langsung dari app *Files* iPhone, lengkap dengan *seek*, *prev/next*, dan dukungan `MediaSession`.
- **Timer Alarm Beneran (PWA):** Preset cepat (`15 dtk`, `1 mnt`, `5 mnt`, `+1 mnt`) dengan *pulse* visual oranye & suara *chime* (Web Audio API) saat selesai.
- **Mode Jam Meja / StandBy (PWA):** Sembunyikan panel kontrol + aktifkan *Screen Wake Lock* agar layar tetap menyala.
- **Kalibrasi Notch & Notch Guide:** Atur posisi `Geser Y` & `Lebar +` (default `52 px` / `-40 px`, tersimpan di `localStorage`) serta garis bantu area notch `162×32 pt`.
- **Animasi Spring:** Kurva pegas bergaya iOS (`.spring(response: 0.42, dampingFraction: 0.76)`) dengan gesture tap & swipe naik/turun.

## Cara Pakai

### 1. Langsung di iPhone 13 (PWA, Tanpa Xcode)
1. Buka **https://voluble-alpaca-874c40.netlify.app** di **Safari iPhone 13**.
2. Tap **Share** → **Add to Home Screen**.
3. Buka sekali dari ikon **DynamicNotch** saat online agar `sw.js` menyimpan cache untuk pemakaian *offline*.

### 2. Jalankan Lokal (Mac / VS Code)
```bash
cd pwa && python3 -m http.server 8080
```
Atau buka `dynamic-island-sim.html` langsung di browser / **Live Server** VS Code.

### 3. Versi SwiftUI (`DynamicNotch.swift`)
- Buat project baru di **Xcode** (iOS App, SwiftUI) atau **Swift Playgrounds** *(Mac/iPad)*.
- Salin isi [`DynamicNotch.swift`](./DynamicNotch.swift) dan hapus file `@main` bawaan agar tidak bentrok.
- Ubah `iPhone13Geometry.notchWidth` / `notchHeight` bila dijalankan di iPhone 13 mini atau Pro Max.

## Catatan

Di iOS standar (tanpa oprek sistem/jailbreak), aplikasi web maupun aplikasi pihak ketiga tidak dapat menampilkan *overlay* melayang di atas aplikasi lain karena pembatasan *sandboxing* Apple. Project ini ditujukan sebagai UI eksperimen mandiri (*standalone*) dan referensi animasi SwiftUI / PWA.
