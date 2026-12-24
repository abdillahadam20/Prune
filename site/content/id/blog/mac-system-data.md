---
title: Kenapa Data Sistem di Mac besar banget, dan apa yang boleh dihapus?
description: Apa saja yang dihitung macOS sebagai Data Sistem, cara mencari folder penyebabnya, dan mana yang aman dihapus.
date: "2026-12-24"
---

Kamu buka Pengaturan Sistem, masuk ke Umum, lalu Penyimpanan. Ternyata yang paling makan tempat bukan foto, tapi bagian abu-abu bernama Data Sistem. Tidak ada tombol hapusnya, dan penjelasannya juga cuma sedikit.

Data Sistem itu sisa hitungan. Setelah macOS memisahkan yang dia kenali, seperti app, foto, dan dokumen, sisanya masuk ke sini: cache, log, snapshot Time Machine, sampai folder tersembunyi milik alat developer. Sebagian aman dihapus, sebagian lagi berisi pengaturanmu.

## Cari folder yang besar

Kebanyakan ada di folder yang disembunyikan Finder. Tempel perintah ini di Terminal untuk mengukur folder yang biasanya besar. Perintah ini cuma membaca.

```sh
cd ~
du -sh Library/{Caches,Developer,Containers,pnpm} .npm .gradle 2>/dev/null
```

Wajar kalau tidak semuanya muncul. Mac yang tidak pernah dipakai membuat app Android, misalnya, biasanya tidak punya `~/.gradle`.

## Mana yang boleh dihapus

| Folder | Isinya | Aman dihapus? |
| --- | --- | --- |
| `~/Library/Caches` | File sementara milik app | Aman, asal app-nya ditutup dulu. Nanti dibuat lagi. |
| `~/.npm/_cacache` | Paket yang pernah diunduh npm | Aman. Cuma install berikutnya yang lebih lama. |
| `~/.gradle/caches` | Unduhan dan hasil build Gradle | Aman. Cuma build berikutnya yang lebih lama. |
| `~/Library/Developer/Xcode/DerivedData` | Hasil build proyek Xcode | Aman, asal Xcode ditutup dulu. Nanti dibuat lagi. |
| `~/Library/Containers` | Data app, termasuk disk milik Docker | Jangan. Hapus isinya dari dalam app-nya. |
| `~/Library/Application Support` | Data tersimpan dan pengaturan | Jangan, kecuali app-nya memang sudah tidak kamu pakai. |

Folder `/System` dan `/Library` biarkan saja. Risikonya tidak sebanding.

## Snapshot Time Machine

Kalau kamu pakai Time Machine, Mac menyimpan snapshot sehari terakhir di disknya sendiri. Daftarnya bisa dilihat dengan:

```sh
tmutil listlocalsnapshots /
```

macOS menghapusnya sendiri kalau butuh ruang, jadi biasanya tidak perlu diapa-apakan. Snapshot ini juga yang sering bikin disk tetap kelihatan penuh padahal kamu baru saja menghapus file besar.

## Cadangan iPhone lama

Satu cadangan iPhone bisa puluhan gigabyte. Sambungkan iPhone, pilih di Finder, lalu klik **Kelola Cadangan** untuk melihat yang tersimpan di Mac. Pastikan kamu punya cadangan yang lebih baru sebelum menghapus yang lama.

## Kalau angkanya tidak turun juga

Kosongkan Trash dulu, lalu restart supaya file sementara dan swap ikut bersih. Halaman Penyimpanan juga kadang butuh waktu untuk menghitung ulang.

## Pakai Prune

Kami membuat [Prune](/id), app Mac gratis dan open source, dan sebagian fiturnya memang untuk ini. [Jelajah disk](/id/guide/disk-map) mengukur folder tersembunyi dan menandai mana yang bisa dibersihkan. Layar [Bersihkan](/id/guide/clean) menghapus cache app, Gradle, pnpm, dan npm setelah kamu konfirmasi. DerivedData, cadangan iPhone, dan snapshot tidak disentuh Prune, jadi untuk itu pakai langkah di atas.
