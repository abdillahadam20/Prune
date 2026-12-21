# Prune

App macOS untuk merawat Mac yang dipakai bekerja dengan AI coding agent. Prune menemukan git worktree dan branch yang sudah selesai, file sementara yang bisa dibuat ulang, app yang menganggur, dan app yang jarang dibuka, lalu membereskannya dengan aman setelah kamu konfirmasi.

Semuanya berjalan di Mac kamu. Tidak ada akun, server, atau data yang dikirim keluar.

> Status: masih tahap awal. Kerangka proyek dan desain sudah ada, fiturnya belum.

## Menjalankan dari kode

Butuh macOS 14 atau lebih baru dan Swift 6 (Xcode atau Command Line Tools).

```sh
swift build
./scripts/test.sh
swift run prune worktrees <folder-repo>
swift run PruneApp
```

## Dokumen

- [Arsitektur dan cara menambah fitur](docs/ARSITEKTUR.md)
- Desain ada di `design/figcraft/` (file FigCraft dan gambar PNG per layar)

## Lisensi

[MIT](LICENSE)
