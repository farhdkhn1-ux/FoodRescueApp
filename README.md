# Food Rescue Mobile (Flutter App)

Aplikasi mobile **Food Rescue (*Food Waste to Animal Feed*)** berbasis **Flutter & Supabase**, terpisah dalam folder dan repository Git sendiri agar tidak bercampur dengan repository website Next.js.

## Fitur Utama
1. **Jelajah Katalog Pakan Ternak** — Data real-time dari Supabase (`foods`, `categories`, `seller_public_profiles`), pencarian bahan/toko/daerah, filter kondisi fisik & kategori, serta tombol **Terdekat (GPS)** ala Shopee.
2. **Peta Toko Interaktif (`Peta Toko`)** — Eksplorasi titik lokasi toko sumber bahan di OpenStreetMap (`flutter_map`) tanpa API key berbayar, lengkap dengan kartu preview toko & navigasi Google Maps.
3. **Halaman Profil Toko** — Banner mitra sumber bahan, total listing/stok, peta lokasi toko, kontak usaha (patuh Zero-Trust `is_phone_public`), dan daftar seluruh bahan pakan toko tersebut.
4. **Detail Bahan Pakan & Pemesanan Atomik** — Memanggil RPC `create_order_atomic` untuk mencegah overselling stok.
5. **Payment Gateway Sheet (QRIS / Virtual Account BCA, BNI, BRI / COD)** — Terintegrasi langsung setelah pemesanan maupun dari halaman riwayat pesanan.
6. **Multi-Role Workspace (Buyer, Seller, Courier, Admin)** — Atur Profil Toko & Pin Peta interaktif (Nominatim + GPS), tambah listing bahan pakan baru, kelola konfirmasi/penyelesaian/pembatalan pesanan, dan ringkasan statistik Admin.

## Konfigurasi & Menjalankan Lokal
```bash
# 1. Salin environment publik Supabase
copy .env.example .env

# 2. Install dependensi Flutter
flutter pub get

# 3. Jalankan aplikasi (Chrome / Android / Emulator)
flutter run -d chrome
# atau build APK Android:
flutter build apk --release
```

## Push ke Repository GitHub Terpisah
Folder `foodrescue_mobile/` sudah dimasukkan ke `.gitignore` repository website dan memiliki `.git` sendiri:
```bash
cd foodrescue_mobile
git add .
git commit -m "feat: initial Food Rescue Flutter mobile app"
git branch -M main
git remote add origin https://github.com/USERNAME/foodrescue-mobile.git
git push -u origin main
```
