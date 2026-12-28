---
title: Bersihkan
description: Pekerjaan selesai dan empat jenis cache yang bisa dihapus layar Bersihkan.
order: 6
section: Screens
---

Bersihkan mencakup pekerjaan selesai dan empat jenis cache:

| Cache | Folder |
| --- | --- |
| Cache app | `~/Library/Caches` |
| Gradle | `~/.gradle/caches` |
| pnpm | `~/Library/pnpm/store` |
| npm | `~/.npm/_cacache` |

Cache akan terisi lagi saat alatnya membutuhkannya, jadi build atau install berikutnya sedikit lebih lama, sekali saja. Cache app yang sedang terbuka dan cache macOS dilewati. Supaya cache sebuah app ikut, tutup dulu app-nya.

Untuk melihat isi sebuah baris, klik panah di ujungnya. Nama-nama di **Rincian** pada rencana juga jalan pintas: klik satu, dan Prune membuka tempatnya.

## Docker

Kalau Docker sedang jalan, Bersihkan juga menampilkan yang tidak lagi dibutuhkan:

- **Cache build Docker:** langkah yang disimpan dari build sebelumnya. Build berikutnya lebih lama, sekali saja.
- **Image Docker lama:** image tanpa nama yang tidak dipakai container mana pun. Prune tidak mencentangnya untukmu.

Klik **Container, volume, dan image** untuk memilih sisanya satu per satu. Tidak ada yang dicentang otomatis di situ, dan yang dipakai container tidak bisa dicentang. Container yang sedang jalan harus dihentikan dulu di Docker.

- **Volume** berisi data, misalnya database. Volume yang dihapus tidak bisa dikembalikan, jadi cek dulu namanya.
- **Container:** yang diubah di dalamnya hilang, tapi volume-nya tetap ada.
- **Image** diunduh lagi saat dibutuhkan. Image buatanmu sendiri harus di-build ulang.

Prune meminta Docker sendiri yang menghapus, dan hanya Docker di komputermu. Docker menyimpan semuanya di satu file besar, jadi ruangnya baru kembali ke Mac setelah beberapa menit. Di Windows, file itu bisa tetap besar lebih lama.
