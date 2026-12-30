---
title: Yang baru
description: Apa saja yang berubah di tiap versi Prune, untuk Mac, Windows, dan Linux.
updated: "2026-12-30"
---

Prune memberi tahu sendiri kalau ada versi baru. Kamu juga bisa mengeceknya lewat ikon gerigi di kanan atas.

## 0.10.0

Uninstall di Mac lebih tuntas, dan Pekerjaan menunjukkan apa yang sudah digabung dan di mana letaknya.

- **Uninstall di Mac.** Sebagian app menyimpan file di folder seperti `.config` dan `.local`. Sekarang Prune menampilkannya juga. Yang dikenali dari namanya saja tidak dicentang, karena bisa jadi milik alat lain. Selama masih ada program yang berjalan dari sana, file itu tidak dihapus.
- **Lokasi pekerjaan.** Tiap pekerjaan menampilkan lokasi foldernya.
- **Salinan tanpa branch.** Salinan yang tidak punya branch sendiri, misalnya untuk pengujian, sekarang menyebut branch mana yang punya commit yang sama. Kalau tidak ada, Prune memperingatkan bahwa commit-nya bisa hilang.
- **Proyek di branch yang sudah digabung.** Daftar baru di Pekerjaan untuk folder proyek yang masih berada di branch yang pekerjaannya sudah masuk versi utama. Klik satu untuk pindah branch di Git. Prune tidak menghapus atau memindahkan apa pun di situ. Nyalakan **Pull request** supaya yang digabung di GitHub juga ketemu.

## 0.9.0

Versi pertama untuk Linux, dan pindaian yang lebih aman dan lebih cepat di semua sistem. Sebaiknya perbarui, karena versi ini juga menutup celah keamanan.

- **Linux.** Prune tersedia sebagai `.deb` untuk Ubuntu, Debian, dan Linux Mint, dan sebagai AppImage untuk Linux lain. Bisa membersihkan cache dan pekerjaan yang selesai, dan menampilkan isi disk, proyek git, dan app kamu. Menutup atau menghapus app belum bisa. [Cara memasangnya](/id/guide/linux).
- **Lebih aman.** Proyek yang sengaja dibuat jahat bisa menjalankan perintah di Mac, atau menimpa file di Mac dan PC Windows, saat dipindai Prune. Keduanya sudah ditutup.
- **Lebih cepat.** Pekerjaan yang banyak di satu proyek dibaca beberapa sekaligus. Di Mac, 30 pekerjaan butuh 3 detik, tadinya 9.
- **Lebih santai.** Layar Git lebih jarang membaca ulang saat kamu memakai app lain.

## 0.8.0

Tahu pekerjaan itu folder yang mana, dan apa yang hilang kalau dihapus.

- **Nama folder.** Pekerjaan menampilkan nama folder tiap pekerjaan di samping proyeknya. Judulnya diambil dari branch, jadi bisa beda dengan nama yang kamu lihat di Finder atau File Explorer.
- **Itu file apa.** Buka satu pekerjaan, dan tiap file yang cuma ada di situ ada keterangannya: hasil build yang bisa dibuat lagi, pengaturan yang bisa berisi password, kunci, database, atau file yang tidak dikenal Prune. Kalau yang tersisa cuma hasil build, Prune memberi tahu. Pekerjaannya tetap tidak dicentang otomatis.
- **Kembang api** di samping pohon saat Prune memindai, sampai 5 Januari. Ikut pilihan **Hiasan musiman** di pengaturan, dan diam kalau komputermu diatur untuk mengurangi gerakan.
- **Perbaikan di Mac:** tulisan Memori terpotong di bagian atas jendela yang lebih kecil.

## 0.7.0

Lihat apa yang masih jalan di proyekmu, dan pilih sendiri yang dihapus dari Docker.

- **Server yang jalan.** Pekerjaan menampilkan dev server yang masih jalan di proyekmu: jenisnya, port-nya, dan apakah Claude atau terminal yang menyalakannya. Buka halamannya, atau hentikan server-nya di Mac. Di Windows, Prune memberi tahu di mana menghentikannya.
- **Per folder.** Proyek dikelompokkan menurut foldernya, lengkap dengan jumlah pekerjaan yang dikerjakan, selesai, atau perlu dicek. Klik satu folder untuk melihat folder itu saja.
- **Cek ulang.** Tombol di tiap daftar di Pekerjaan membaca ulang pekerjaanmu dalam hitungan detik, tanpa pindai penuh.
- **Status lebih jelas.** File yang belum di-commit selalu dihitung, juga saat pekerjaannya sedang dipakai program. Prune sekarang memberi tahu kalau sebuah pekerjaan dibiarkan kosong, atau semua file-nya sudah ada di versi utama.
- **Docker, satu per satu.** Pilih volume, container, dan image mana yang dihapus. Tidak ada yang dicentang otomatis, dan yang sedang dipakai tidak bisa dicentang. Volume yang dihapus tidak bisa dikembalikan.

## 0.6.0

Ruang kembali dari Docker, dan layar Bersihkan yang lebih jelas.

- **Docker.** Bersihkan menampilkan yang tidak lagi dibutuhkan Docker: cache build-nya dan image lama tanpa nama. Volume dan container tidak pernah disentuh. Docker-nya harus sedang jalan.
- **Lihat isinya.** Lihat isi tiap baris di Bersihkan, dan klik nama di rencana untuk membuka tempatnya.
- **Tombol Bersihkan.** Setelah bersih-bersih, tombol Bersihkan muncul lagi sendiri begitu kamu mencentang sesuatu atau pindah layar.

## 0.5.0

Tampilan kaca yang baru, dan pembaruan yang lebih praktis.

- **Tampilan kaca.** Sekarang hanya kartunya yang kaca, di atas beberapa warna lembut. Tampilannya sama di Mac dan Windows, dan wallpaper tidak lagi membuat tulisan susah dibaca.
- **Perbaikan kecil terpasang sendiri di Mac.** Versi yang isinya hanya perbaikan, misalnya 0.5.1, dipasang saat Prune tidak kamu pakai. Bisa dimatikan di pengaturan.
- **Pertanyaan soal versi baru.** Prune bertanya apakah kamu mau memperbarui. Pilih Nanti, dan Prune bertanya lagi seminggu kemudian.
- **Yang baru.** Setelah pembaruan yang membawa hal baru, Prune menampilkan sekali apa yang berubah, dan cara mendukungnya.

## 0.4.1

Perbaikan kecil untuk tampilan kaca.

- **Tampilan kaca di Mac.** Sebelumnya baru terlihat setelah Prune dibuka ulang. Sekarang jendelanya langsung berubah begitu kamu menyalakan atau mematikannya.
- **Salju.** Di Mac dan Windows, salju Natal terus turun selama kamu memakai Prune, dan berhenti saat kamu pindah ke app lain.

## 0.4.0

Prune sekarang juga membantu merapikan folder biasa, di Mac dan Windows. Sebaiknya perbarui, karena versi ini juga menutup celah keamanan.

- **Rapikan folder mana pun.** Buka Pekerjaan, lalu Folder. Isi Downloads, Documents, Desktop, atau folder pilihanmu dikelompokkan beserta alasannya: installer, file kembar, arsip yang sudah dibuka, tangkapan layar lama, dan file yang berbulan-bulan tidak disentuh.
- **Grid atau daftar.** Lihat file sebagai gambar atau baris, urutkan menurut ukuran, umur, atau nama, dan tampilkan besar dulu sebelum memutuskan.
- **Kamu yang memilih.** Tidak ada yang dicentang otomatis. Yang kamu centang masuk Trash atau Recycle Bin, atau dihapus permanen kalau itu pilihanmu.
- **Tur singkat** untuk yang baru memakai Prune. Bisa dibuka lagi dari pengaturan.
- **Tampilan kaca,** terang atau gelap. Prune bertanya sekali apakah kamu mau mencobanya, dan kamu bisa kembali kapan saja.
- **Hiasan musiman** dari 15 Desember sampai 5 Januari: lampu, salju, dan topi di skor kamu. Bisa dimatikan di pengaturan.
- **Keamanan.** Proyek git bisa menyebut program di pengaturannya sendiri, dan git menjalankannya saat Prune memindai proyek itu. Sekarang Prune membaca proyek tanpa menjalankannya. Di Mac, pembaruan juga hanya dipasang kalau sertifikatnya sama dengan versi yang kamu pakai.

## 0.3.1

Perbaikan untuk Uninstall di Mac. Di Windows tidak ada yang berubah.

- **Scroll.** Daftar tetap bisa di-scroll selama Prune sedang meng-uninstall atau membersihkan.
- **App yang sedang dipakai.** Kalau uninstall tertahan program lain, Prune menyebut programnya, dan tidak lagi menunggu setengah menit dulu.
- **Izin.** App yang butuh izin macOS punya tombol **Beri izin** yang langsung membuka pengaturannya.

## 0.3.0

25 Desember 2026

Banyak dari versi ini berasal dari orang pertama yang mencoba Prune di Windows.

- **Mode gelap.** Pilihannya ada di pengaturan. Bawaannya tetap terang.
- **Semua disk.** Jelajah disk menampilkan tiap disk dan sisa ruangnya, tidak cuma disk utama.
- **Ringkasan komputer.** Model, prosesor, memori, versi sistem, dan disk ada di bagian bawah Beranda.
- **Saat dinyalakan.** Program yang ikut menyala bersama komputer tampil di Optimalkan. Dari sana kamu bisa membuka lokasinya atau mencari tahu itu program apa.
- **Uninstall.** Urutkan app menurut ukuran, nama, atau tanggal pasang, dan pilih sisa file mana yang ikut dibuang.
- **Memori.** Setelah app ditutup, Prune menunjukkan memori sebelum dan sesudahnya. Dulu angkanya bisa lebih besar dari yang benar-benar kembali.
- **Ukuran di Windows** sekarang sama dengan yang tertulis di File Explorer.
- **Izin di Mac.** Pemindaian tidak lagi masuk ke folder Apple Music dan Photos, yang membuat macOS meminta akses. Semua versi sekarang ditandatangani dengan sertifikat yang sama, jadi macOS bisa mengingat jawabanmu setelah update. Setelah versi ini kamu mungkin masih ditanya sekali lagi.

## 0.2.0

24 Desember 2026

- **Versi pertama untuk Windows** 10 dan 11, dengan tujuh layar yang sama.
- **Tampilan baru di Mac.** Menunya pindah ke atas, dan Beranda dimulai dengan satu tombol pindai.
- **Pekerjaan.** Centang sendiri pekerjaan atau folder, lalu pilih Trash atau hapus permanen.
- **Uninstall** di Mac juga bisa untuk app dari Homebrew, app yang masih terbuka, dan app yang butuh password Mac.
- **Git** menampilkan riwayat tiap branch.
- **Masukan** bisa ditulis dan dikirim dari dalam app.

## 0.1.0

23 Desember 2026

Versi pertama, untuk Mac: Pekerjaan, Git, Bersihkan, Optimalkan, Uninstall, dan Jelajah disk.
