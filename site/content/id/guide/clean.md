---
title: Bersihkan
description: Pekerjaan selesai dan lima jenis cache yang bisa dihapus layar Bersihkan.
order: 6
section: Screens
---

Bersihkan mencakup pekerjaan selesai dan lima jenis cache:

| Cache | Folder |
| --- | --- |
| Cache app | `~/Library/Caches` |
| Gradle | `~/.gradle/caches` |
| pnpm | `~/Library/pnpm/store` |
| npm | `~/.npm/_cacache` |
| Go | `~/Library/Caches/go-build` |

Cache akan terisi lagi saat alatnya membutuhkannya, jadi build atau install berikutnya sedikit lebih lama, sekali saja. Cache app yang sedang terbuka dan cache macOS dilewati. Supaya cache sebuah app ikut, tutup dulu app-nya.
