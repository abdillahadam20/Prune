---
title: Pull request
description: Bagaimana Prune menanyakan ke GitHub tugas mana yang sudah di-merge, dan apa yang dia lakukan.
order: 5
section: Screens
---

Git tidak selalu bisa tahu bahwa sebuah branch sudah di-merge, misalnya setelah squash merge di GitHub. Klik **Pull request** di bagian atas layar Pekerjaan dan Prune akan bertanya ke GitHub lewat alat [gh](https://cli.github.com). Pasang alatnya dan jalankan `gh auth login` sekali. Prune tidak menyimpan password atau token. Pull request yang masih terbuka, dan yang di-merge dalam 7 hari terakhir, lalu muncul di bagian atas. Klik satu untuk membukanya di GitHub.

Tugas hasil squash merge baru dihitung selesai kalau commit terakhirnya sama dengan yang di-merge GitHub. Foldernya lalu dihapus dan branch-nya disimpan. GitLab belum didukung.
