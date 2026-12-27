---
title: Cara membersihkan git worktree lama tanpa kehilangan kerjaan
description: Worktree mana yang aman dihapus, kenapa git menghapus file .env tanpa peringatan, dan apa yang dilakukan setelah squash merge.
date: "2026-12-24"
image: /og/clean-up-git-worktrees.png
tags: [developer, disk]
---

::short-answer
Worktree boleh dihapus kalau branch-nya sudah digabung dan `git status` bersih. Cek dulu file yang di-ignore seperti `.env`, karena git menghapusnya tanpa bilang apa-apa.
::

## Lihat mana yang sudah selesai

```sh
git worktree list
git fetch
git branch --merged origin/main
```

Baris terakhir menampilkan branch yang sudah masuk semua ke main. Branch yang baru dibuat tadi pagi dan belum ada commit-nya juga ikut muncul, jadi baca namanya.

## Yang dijaga git, dan yang tidak

Ini sudah kami coba dengan git 2.56. Begini `git worktree remove` memperlakukan file kamu:

::file-rows
---
rows:
  - { name: "total.ts", note: "Diubah, belum di-commit", verdict: "Git berhenti dan memberi tahu", tone: go }
  - { name: "catatan.md", note: "File baru, belum ditambahkan", verdict: "Git berhenti dan memberi tahu", tone: go }
  - { name: ".env", note: "Ada di .gitignore", verdict: "Dihapus tanpa pesan", tone: stay }
---
::

Jadi lihat dulu file yang di-ignore, dan salin yang kamu butuhkan. Tandanya `!!`.

```sh
git -C ../shop-fix status --ignored --short
```

## Hapus

```sh
git worktree remove ../shop-fix
git branch -d fix/total
```

Kalau git menolak, jangan tambahkan `--force`. Lihat dulu apa yang dia temukan. `-d` huruf kecil jadi pengecekan kedua, karena cuma menghapus branch yang sudah digabung.

## Setelah squash merge

Git bilang branch-nya belum digabung, padahal sudah:

```
error: the branch 'fix/squash' is not fully merged
```

Squash membuat commit baru di main, jadi git tidak mengenali commit kamu. Cek pull request-nya di GitHub. Kalau sudah digabung dan kamu tidak menambah apa-apa lagi, `git branch -D` aman. Kalau ragu, simpan saja branch-nya. Ukurannya hampir tidak ada.

## Foldernya telanjur dihapus?

`git worktree prune` membersihkan catatan yang disimpan git. File kamu tidak disentuh.

::try-prune{title="Prune mengecek semua ini untukmu"}
[Pekerjaan](/id/guide/work) memeriksa worktree dari semua proyekmu. Yang langsung tercentang cuma yang sudah digabung, bersih, dan tidak punya file lokal sendiri. Prune tidak pernah memakai `--force`.
::
