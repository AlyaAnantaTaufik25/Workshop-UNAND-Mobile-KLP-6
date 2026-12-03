# SIM Workshop UNAND — Aplikasi Mobile Peserta

Repositori ini berisi **aplikasi Flutter untuk peserta** (folder [`mobile/`](mobile/README.md)).

## Backend tunggal

Aplikasi ini **tidak memiliki backend sendiri**. Seluruh data dibaca dan ditulis ke backend yang sama dengan
portal web, yaitu repositori **WorkshopFTIPPSI**. Di sana backend Express sekaligus menyajikan aplikasi web,
sehingga hosting cukup satu server (Node.js + MySQL):

```bash
# di repositori WorkshopFTIPPSI
npm run setup   # dependensi, build frontend, migrasi database
npm start       # http://localhost:5000 → web + API (/api/v1)
```

Arahkan aplikasi mobile ke API tersebut:

```bash
cd mobile
flutter run --dart-define=API_BASE_URL=https://domain-anda/api/v1
# emulator Android lokal: bawaan http://10.0.2.2:5000/api/v1
```

Kontrak endpoint yang dipakai aplikasi: [`docs/api-contract.md`](docs/api-contract.md).

## Aktor

Aplikasi mobile **khusus untuk Peserta** (mahasiswa UNAND & peserta umum). Humas, Sekretariat Rektor, Mitra,
dan Rektor memakai portal web.
