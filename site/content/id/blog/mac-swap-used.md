---
title: Swap di Mac besar, apakah masalah?
description: Apa itu swap, warna mana di Monitor Aktivitas yang perlu kamu perhatikan, dan cara menurunkannya.
date: "2026-12-24"
---

Di Monitor Aktivitas ada baris Pertukaran yang Digunakan, atau Swap Used kalau Mac kamu berbahasa Inggris. Di Mac yang sibuk, isinya bisa beberapa gigabyte. Angka besar saja belum tentu masalah. Yang perlu dilihat adalah warna grafik di sebelahnya.

## Apa itu swap

Waktu memori mulai penuh, macOS memindahkan bagian yang sedang tidak dipakai ke disk. Itulah swap. Berkat swap, kamu bisa membuka lebih banyak app daripada yang muat di memori. Tapi disk jauh lebih lambat dari memori, jadi app yang sempat dipindah ke sana kadang tersendat waktu dibuka lagi.

## Lihat warnanya

Buka Monitor Aktivitas, klik **Memori**, lalu lihat grafik Tekanan Memori di bagian bawah. [Penjelasan dari Apple](https://support.apple.com/guide/activity-monitor/check-if-your-mac-needs-more-ram-actmntr34865/mac) kira-kira begini:

| Warna | Artinya |
| --- | --- |
| Hijau | Memori dipakai dengan efisien. |
| Kuning | Suatu saat mungkin butuh memori lebih besar. |
| Merah | Mac kamu butuh memori lebih besar. |

Kalau swap 4 GB tapi grafiknya hijau, biarkan saja. Kalau grafiknya kuning atau merah dan Mac terasa lambat, tutup beberapa app.

Kalau cuma mau lihat angkanya, pakai Terminal:

```sh
sysctl vm.swapusage
```

## Cara menurunkannya

1. Di Monitor Aktivitas, klik kolom **Memori** supaya yang terbesar ada di atas. Browser muncul sebagai banyak baris terpisah, jadi totalnya sering tidak kelihatan.
2. Tutup app yang tidak dipakai dengan Command-Q. Menutup jendelanya saja sering kali tidak menutup app-nya.
3. Cari yang kelupaan, misalnya emulator Android, Docker, atau server di tab terminal.
4. Kalau masih tinggi, restart. Swap mulai lagi dari nol.

Angkanya tidak selalu langsung turun begitu app ditutup. macOS baru mengambil kembali isi swap saat dibutuhkan.

## Apakah swap bikin SSD cepat rusak?

Setiap SSD punya batas jumlah penulisan, dan swap memang menambahnya. Untuk pemakaian biasa, ini tidak perlu dikhawatirkan. Kalau grafiknya merah seharian setiap hari, kamu akan lebih dulu terganggu karena Mac lambat, dan solusinya memang Mac dengan memori lebih besar.

Kamu juga tidak perlu app yang "membersihkan" memori terus-menerus. macOS memakai memori kosong untuk menyimpan file yang sering dibuka. Kalau dikosongkan paksa, file itu cuma harus dibaca ulang dari disk.

## Pakai Prune

[Prune](/id) adalah app Mac gratis dan open source buatan kami. Layar [Optimalkan](/id/guide/optimize) menjumlahkan tiap app dengan semua proses pembantunya, jadi browser cukup satu baris. App yang 30 menit tidak disentuh naik ke atas. Kamu yang memilih mana yang ditutup, dan app ditutup dengan cara biasa, jadi kalau ada yang belum disimpan tetap ditanya dulu.
