---
title: Swap di Mac besar, apakah masalah?
description: Apa itu swap, warna mana di Monitor Aktivitas yang perlu kamu perhatikan, dan cara menurunkannya.
date: "2026-12-24"
image: /og/mac-swap-used.png
tags: [memory]
---

::short-answer
Biasanya tidak. Lihat warna grafik Tekanan Memori, bukan angkanya. Kalau hijau, Mac kamu baik-baik saja, meskipun swap-nya beberapa gigabyte.
::

## Lihat warnanya

Buka Monitor Aktivitas, klik **Memori**, lalu lihat grafik di bagian bawah. [Penjelasan dari Apple](https://support.apple.com/guide/activity-monitor/check-if-your-mac-needs-more-ram-actmntr34865/mac) kira-kira begini:

::memory-colours
---
colours:
  - { name: "Hijau", text: "Memori dipakai dengan baik. Biarkan saja." }
  - { name: "Kuning", text: "Suatu saat mungkin butuh memori lebih." }
  - { name: "Merah", text: "Butuh memori lebih. Tutup sesuatu." }
---
::

## Apa itu swap

Waktu memori penuh, macOS memindahkan bagian yang tidak dipakai ke disk. Jadi kamu bisa membuka lebih banyak app, tapi disk jauh lebih lambat. Makanya app kadang tersendat waktu dibuka lagi.

## Cara menurunkannya

1. Klik kolom **Memori** supaya yang terbesar ada di atas. Browser terbagi jadi banyak baris.
2. Tutup yang tidak dipakai dengan Command-Q. Menutup jendelanya saja sering tidak cukup.
3. Cari yang kelupaan: emulator Android, Docker, atau server di tab terminal.
4. Masih tinggi? Restart. Swap mulai lagi dari nol.

Setelah app ditutup, angkanya kadang tidak langsung turun. Itu normal.

## Dua hal yang tidak perlu dikhawatirkan

**"Swap bikin SSD cepat rusak."** Swap memang menulis ke disk, tapi untuk pemakaian biasa tidak perlu dipikirkan.

**"Harus pakai app pembersih memori."** macOS memakai memori kosong untuk menyimpan file yang sering dibuka. Kalau dikosongkan paksa, file itu cuma dibaca ulang dari disk.

::try-prune{title="Lihat app mana yang makan memori"}
[Optimalkan](/id/guide/optimize) menjumlahkan tiap app dengan proses pembantunya, jadi browser cukup satu baris. Kamu pilih mana yang ditutup, dan kalau ada yang belum disimpan tetap ditanya dulu.
::
