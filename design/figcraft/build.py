#!/usr/bin/env python3
"""Generates the Prune screens as SVG, then figcraft-cli imports them as editable frames."""
import json, math, os, subprocess, html
HERE = os.path.dirname(os.path.abspath(__file__))
W, H = 1440, 900
INK, DIM, FAINT, LINE = '#2E3036', '#6F7177', '#A3A49F', '#E7E6E1'
RAIL, PANEL, TRACK = '#F5F5F2', '#FAFAF8', '#EFEEEA'
GREEN, AMBER, RED, BLUE, VIOLET, GRAY = '#2E8B57', '#B9770E', '#C4432B', '#2F6FDE', '#7A5AD6', '#9B9C98'
TINT = {GREEN: '#D3EBDC', AMBER: '#F4E2BC', BLUE: '#D6E2F7', RED: '#F6D9D2', VIOLET: '#E3DAF7'}
FONT = 'Gilroy'
BRAND = '#267A4C'
DEEP = {GREEN: '#1F6B41', AMBER: '#8A5806', BLUE: '#1F4FA8', RED: '#96301D', VIOLET: '#553BA6'}
ICON = {
 'home': '<path d="M3 9.5 10 3l7 6.5V17h-4.5v-5h-5v5H3z"/>',
 'branch': '<circle cx="5" cy="4.5" r="2"/><circle cx="5" cy="15.5" r="2"/><circle cx="15" cy="6.5" r="2"/><path d="M5 6.5v7M15 8.5c0 4-10 1.500-10 5"/>',
 'clean': '<path d="M10 2.500l1.700 4.800 4.800 1.700-4.800 1.700L10 15.500l-1.700-4.800L3.500 9l4.800-1.700zM15.500 14v3.500M13.750 15.750h3.500"/>',
 'bolt': '<path d="M11 2 4 11.500h5L8 18l7.500-9.500h-5z"/>',
 'trash': '<path d="M3.500 6h13M8 6V3.500h4V6M5.500 6l.8 11h7.400l.8-11M8.500 9.500v4.500M11.500 9.500v4.500"/>',
 'map': '<rect x="3" y="3" width="14" height="14" rx="2.500"/><path d="M10.500 3v14M10.500 10H17"/>',
 'lock': '<rect x="4.500" y="9" width="11" height="8" rx="2"/><path d="M7 9V6.500a3 3 0 0 1 6 0V9"/>',
 'check': '<path d="M4.500 10.500l3.500 3.500 7.500-8"/>',
 'chip': '<rect x="5" y="5" width="10" height="10" rx="2"/><path d="M8 2.500V5M12 2.500V5M8 15v2.500M12 15v2.500M2.500 8H5M2.500 12H5M15 8h2.500M15 12h2.500"/>',
 'power': '<path d="M10 3v6.500M6 5.500a6 6 0 1 0 8 0"/>',
 'clock': '<circle cx="10" cy="10" r="7"/><path d="M10 6v4.300l2.700 1.700"/>',
}
MARK = '''<g fill="none" stroke="#17181C" stroke-width="80" stroke-linecap="butt" stroke-linejoin="round"><path d="M965 495V1545"/><path d="M965 1165C965 1090 1000 1027 1050 977L1268 760"/><path d="M665 885C665 960 700 1022 745 1072L880 1207C925 1255 965 1320 965 1400"/></g><circle cx="1268" cy="760" r="108" fill="#17181C"/><circle cx="965" cy="495" r="108" fill="#2E8B57"/>'''
NAVICON = {'Ringkasan': 'home', 'Pekerjaan': 'branch', 'Bersihkan': 'clean', 'Optimalkan': 'bolt', 'Uninstall': 'trash', 'Jelajah disk': 'map'}

DOT = 'fill="#FFFFFF" stroke="none"'
APPS = {
 'Klien API': ('#D9622B', '<path d="M6.5 9.500h10M13.500 6.500l3 3-3 3M17.500 15h-10M10.500 12l-3 3 3 3"/>'),
 'Lembar Kerja': ('#2E8B57', '<path d="M6.500 6.500h11v11h-11zM6.500 10.200h11M10.300 6.500v11M6.500 13.900h11"/>'),
 'Penampil Data': ('#C48A12', '<path d="M6.500 7h11M6.500 11h5M6.500 15h3.500"/><circle cx="14.500" cy="14" r="2.800"/><path d="M16.600 16.100l1.900 1.900"/>'),
 'Server Lokal': ('#B8402C', '<rect x="6.500" y="6.500" width="11" height="4.500" rx="1.300"/><rect x="6.500" y="13" width="11" height="4.500" rx="1.300"/><circle cx="9" cy="8.750" r=".9" %s/><circle cx="9" cy="15.250" r=".9" %s/>' % (DOT, DOT)),
 'Mesin Database': ('#6A46C4', '<ellipse cx="12" cy="7.800" rx="5" ry="2"/><path d="M7 7.800v8.400c0 1.100 2.200 2 5 2s5-.9 5-2V7.800M7 12c0 1.100 2.200 2 5 2s5-.9 5-2"/>'),
 'Daftar Tugas': ('#2F6FDE', '<path d="M6.300 8.300l1.200 1.200 2.200-2.500M6.300 14.800l1.200 1.200 2.200-2.500M12.500 8.500h5M12.500 15h5"/>'),
 'Editor Video': ('#2E3036', '<rect x="6" y="7.500" width="12" height="9.500" rx="1.800"/><path d="M10.700 10.200v4.100l3.300-2.050z" fill="#FFFFFF"/>'),
 'Emulator HP': ('#1F8A8A', '<rect x="8" y="5.500" width="8" height="13" rx="1.900"/><path d="M11 16h2"/>'),
 'Presentasi': ('#C9477A', '<path d="M5.800 6.800h12.400M7 6.800v7.700h10V6.800M12 14.500v1.500M9.500 18.300l2.500-2.300 2.500 2.300M9.700 11.800v-1M12 11.800V9.300M14.300 11.800v-1.700"/>'),
 'Perekam Rapat': ('#8A5AD0', '<rect x="9.800" y="5.300" width="4.400" height="7.700" rx="2.200"/><path d="M7.300 11.300a4.700 4.700 0 009.400 0M12 16v2.600"/>'),
 'Browser': ('#3B7DD8', '<circle cx="12" cy="12" r="6"/><path d="M6 12h12M12 6c2.300 2 2.300 10 0 12M12 6c-2.300 2-2.300 10 0 12"/>'),
 'Editor Kode': ('#3A4A8C', '<path d="M9 8l-3.500 4L9 16M15 8l3.500 4-3.500 4"/>'),
 'Terminal': ('#3F4147', '<path d="M6.800 8.300l3.400 3.500-3.400 3.500M12.200 16h5"/>'),
}
class S:
    def __init__(s): s.o = []
    def rect(s, x, y, w, h, fill, r=0, stroke=None, sw=1):
        s.o.append(f'<rect x="{x:.1f}" y="{y:.1f}" width="{max(w,0):.1f}" height="{h:.1f}" rx="{r}" fill="{fill}"' + (f' stroke="{stroke}" stroke-width="{sw}"' if stroke else '') + '/>')
    def line(s, x1, y1, x2, y2, c=LINE, w=1): s.o.append(f'<path d="M{x1} {y1}L{x2} {y2}" stroke="{c}" stroke-width="{w}" fill="none"/>')
    def path(s, d, stroke=INK, w=1.5, fill='none'): s.o.append(f'<path d="{d}" stroke="{stroke}" stroke-width="{w}" fill="{fill}" stroke-linecap="round" stroke-linejoin="round"/>')
    def circle(s, x, y, r, fill): s.o.append(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}"/>')
    def t(s, x, y, txt, size=14, w=500, c=INK, a='start', ls=0):
        s.o.append(f'<text x="{x:.1f}" y="{y:.1f}" font-family="{FONT}" font-size="{size}" font-weight="{w}" fill="{c}" text-anchor="{a}"' + (f' letter-spacing="{ls}"' if ls else '') + f'>{html.escape(txt)}</text>')
    def check(s, x, y, on=True):
        if on:
            s.rect(x, y, 16, 16, BRAND, 4); s.path(f'M{x+4} {y+8.2}l2.8 2.8 5.2-5.8', '#FFFFFF', 1.8)
        else: s.rect(x + .5, y + .5, 15, 15, '#FFFFFF', 4, FAINT, 1)
    def icon(s, name, x, y, c=INK, size=20, w=1.6):
        s.o.append(f'<g transform="translate({x:.1f} {y:.1f}) scale({size/20:.3f})" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round">{ICON[name]}</g>')
    def badge(s, name, x, y, c, size=36):
        s.rect(x, y, size, size, TINT[c], size * .28); s.icon(name, x + (size - 20) / 2, y + (size - 20) / 2, DEEP[c])
    def folder(s, x, y, c, k=1.0):
        s.o.append(f'<g transform="translate({x:.1f} {y:.1f}) scale({k})"><path d="M0 3a2 2 0 0 1 2-2h6.2l2.4 3H22a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2H2a2 2 0 0 1-2-2z" fill="{DEEP[c]}"/><rect x="0" y="7" width="24" height="13" rx="2" fill="{c}"/></g>')
    def app(s, x, y, name, c):
        s.rect(x, y, 28, 28, c, 7); s.t(x + 14, y + 19.5, name[0], 15, 700, '#FFFFFF', 'middle')
    def mark(s, x, y, h):
        k = h / 1198
        s.o.append(f'<g transform="translate({x - 605 * k:.2f} {y - 367 * k:.2f}) scale({k:.5f})">{MARK}</g>')
    def img(s, name, x, y, size):
        """An invented app: a coloured tile with a white glyph on a 24-unit grid."""
        c, glyph = APPS[name]; k = size * .86 / 24; x += size * .07; y += size * .07
        s.o.append(f'<g transform="translate({x:.2f} {y:.2f}) scale({k:.4f})"><rect x="1" y="1" width="22" height="22" rx="5.5" fill="{c}"/>'
                   f'<g fill="none" stroke="#FFFFFF" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">{glyph}</g></g>')
    def svg(s): return f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">' + ''.join(s.o) + '</svg>'

NAV = [('Ringkasan', ''), ('Pekerjaan', '10'), ('Bersihkan', '24,3 GB'), ('Optimalkan', '6'), ('Uninstall', '4'), ('Jelajah disk', '')]
MX, MR = 288, 1024          # main column
LX, LR = 1112, 1408         # ledger column

def chrome(s, active):
    s.rect(0, 0, W, H, '#FFFFFF'); s.rect(0, 0, 232, H, RAIL); s.line(232, 0, 232, H)
    for i, c in enumerate(['#FF5F57', '#FEBC2E', '#28C840']): s.circle(26 + i * 20, 26, 6, c)
    s.mark(26, 58, 34); s.t(58, 84, 'Prune', 21, 700, ls=-.5)
    for i, (n, c) in enumerate(NAV):
        y = 124 + i * 40
        if n == active: s.rect(12, y - 22, 208, 34, '#E6E5DF', 8)
        s.icon(NAVICON[n], 24, y - 15, INK if n == active else '#6F7177')
        s.t(54, y, n, 15, 600 if n == active else 500, INK if n == active else '#50535A')
        if c: s.t(208, y, c, 13, 500, DIM, 'end')
    for i, (n, v, f, col) in enumerate([('Memori', '9,4 dari 16 GB', .59, INK), ('Swap', '17,5 dari 18,4 GB', .95, RED), ('Disk', '14 GB kosong', .94, RED)]):
        y = 748 + i * 46
        s.t(24, y, n, 13, 500, DIM); s.t(208, y, v, 13, 600, INK, 'end')
        s.rect(24, y + 9, 184, 4, '#E3E2DC', 2); s.rect(24, y + 9, 184 * f, 4, col, 2)
    # ledger
    s.rect(1080, 0, 360, H, PANEL); s.line(1080, 0, 1080, H)
    s.t(LX, 74, 'Rencana', 14, 500, DIM)
    s.t(LX, 126, '24,3 GB', 46, 700, ls=-1.6)
    s.t(LX, 152, 'disk dibebaskan, plus 1,7 GB memori', 14, 500, DIM)
    y = 204
    def head(label, amt):
        nonlocal y
        s.line(LX, y - 22, LR, y - 22); s.icon(NAVICON[label], LX, y - 12, INK, 15); s.t(LX + 23, y, label, 13, 700); s.t(LR, y, amt, 13, 700, INK, 'end'); y += 28
    def item(label, amt, c=INK):
        nonlocal y
        s.t(LX, y, label, 14, 500, c); s.t(LR, y, amt, 14, 500, DIM, 'end'); y += 26
    head('Bersihkan', '24,3 GB')
    for l, a in [('5 pekerjaan selesai', '6,1 GB'), ('Cache app', '13,0 GB'), ('Gradle', '2,6 GB'), ('pnpm', '1,9 GB'), ('npm', '0,4 GB'), ('Cache umum', '0,4 GB')]: item(l, a)
    y += 24; head('Optimalkan', '1,7 GB')
    for l, a in [('Tutup Klien API', '520 MB'), ('Tutup Lembar Kerja', '440 MB'), ('Server Lokal tidak menyala otomatis', '780 MB')]: item(l, a)
    y += 24; head('Uninstall', '0 GB'); item('Belum ada yang dipilih', '', DIM)
    s.rect(LX, 786, LR - LX, 50, BRAND, 10); s.t((LX + LR) / 2, 817, 'Jalankan rencana', 15, 600, '#FFFFFF', 'middle')
    s.t((LX + LR) / 2, 862, 'Kamu konfirmasi dulu sebelum ada yang dihapus.', 12.5, 500, DIM, 'middle')

def logo():
    s = S(); s.rect(0, 0, W, H, '#FAFAF8')
    s.rect(200, 250, 400, 400, '#FFFFFF', 96, LINE, 1.5); s.mark(322, 318, 264)
    s.mark(780, 345, 210); s.t(960, 512, 'Prune', 150, 700, ls=-5)
    for i, sz in enumerate((64, 32, 16)):
        x = 200 + i * 110; s.rect(x, 720, sz, sz, '#FFFFFF', sz * .24, LINE, 1); s.mark(x + sz * .3, 720 + sz * .17, sz * .66)
    for i, (n, c) in enumerate([('Logo #17181C', '#17181C'), ('Teks #2E3036', INK), ('Hijau #2E8B57', GREEN), ('Tombol #267A4C', BRAND), ('Kertas #FAFAF8', '#FAFAF8')]):
        x = 560 + i * 170; s.rect(x, 720, 40, 40, c, 8, LINE, 1); s.t(x + 52, 746, n, 14, 500, DIM)
    return s

MINI = {'Optimalkan': ['Klien API', 'Lembar Kerja', 'Penampil Data', 'Server Lokal', 'Mesin Database', 'Daftar Tugas'], 'Uninstall': ['Editor Video', 'Emulator HP', 'Presentasi', 'Perekam Rapat']}
def ringkasan():
    s = S(); chrome(s, 'Ringkasan')
    s.t(MX, 74, 'Senin, 21 Desember', 14, 500, DIM)
    s.t(MX - 6, 206, '62', 148, 700, ls=-6)
    s.t(504, 136, 'Mac kamu perlu dirapikan', 34, 700, ls=-.9)
    s.t(504, 172, 'Disk hampir penuh dan memori sudah meluber ke disk.', 16, 500, DIM)
    s.t(504, 196, 'Ada tiga hal yang bisa dibereskan sekarang.', 16, 500, DIM)
    hist = [78, 76, 77, 73, 70, 66, 62]
    sp = [(944 + i * 80 / 6, 150 - (v - 55) * 1.9) for i, v in enumerate(hist)]
    s.path('M' + 'L'.join(f'{x:.1f} {y:.1f}' for x, y in sp), AMBER, 2); s.circle(sp[-1][0], sp[-1][1], 4, AMBER)
    s.t(1024, 178, 'turun 16 poin', 13, 600, DEEP[AMBER], 'end'); s.t(1024, 196, 'dalam 7 hari', 12.5, 500, FAINT, 'end')
    full = MR - MX
    for a, b, lab in [(0, 50, 'Bermasalah'), (50, 80, 'Perlu dirapikan'), (80, 100, 'Sehat')]:
        x = MX + full * a / 100; w = full * (b - a) / 100 - 3
        s.rect(x, 246, w, 6, AMBER if a == 50 else TRACK, 3); s.t(x, 276, lab, 13, 600 if a == 50 else 500, INK if a == 50 else FAINT)
    s.circle(MX + full * .62, 249, 9, '#FFFFFF'); s.circle(MX + full * .62, 249, 6, INK)
    y = 322
    for col, ttl, sub, val in [(GREEN, 'Bersihkan', '5 pekerjaan selesai dan 5 jenis file sementara', '24,3 GB'), (AMBER, 'Optimalkan', '6 app menganggur, dan swap sudah 17,5 GB', '2,4 GB'), (VIOLET, 'Uninstall', '4 app sudah lama tidak dibuka', '6,4 GB')]:
        s.line(MX, y, MR, y); s.badge(NAVICON[ttl], MX, y + 20, col, 40)
        s.t(MX + 58, y + 36, ttl, 18, 600); s.t(MX + 58, y + 59, sub, 14, 500, DIM); s.t(MR - 26, y + 46, val, 24, 600, INK, 'end', -.5)
        s.path(f'M{MR - 8} {y + 33}l6 6-6 6', FAINT, 1.8)
        if ttl == 'Bersihkan':
            x = 690
            for g, c in [(13, '#2E8B57'), (6.1, '#5FAE82'), (2.6, '#8CC7A5'), (1.9, '#B5DCC6'), (.8, '#D3EBDC')]:
                w = 170 * g / 24.4; s.rect(x, y + 35, w - 2, 10, c, 3); x += w
        else:
            for i, n in enumerate(MINI[ttl]): s.img(n, 686 + i * 32, y + 23, 34)
        y += 80
    s.line(MX, y, MR, y)
    s.t(MX, 618, 'Isi disk', 18, 600); s.t(MX + 88, 618, '14 GB kosong dari 228 GB', 14, 500, DIM)
    s.t(MR - 16, 618, 'Lihat isinya', 14, 600, DEEP[GREEN], 'end'); s.path(f'M{MR - 7} 607l5 5-5 5', DEEP[GREEN], 1.8)
    x = MX
    parts = [('Proyek', 71, BLUE), ('Aplikasi', 39, VIOLET), ('File sementara', 18.2, AMBER), ('Sistem dan lainnya', 85.8, GRAY), ('Kosong', 14, TRACK)]
    for n, g, c in parts:
        w = full * g / 228; s.rect(x, 640, w - 3, 30, c, 4); x += w
    for i, (n, g, c) in enumerate(parts):
        lx = MX + i * full / 5
        s.rect(lx, 700, 10, 10, c, 2, None if n != 'Kosong' else FAINT); s.t(lx + 18, 710, n, 13.5, 500, DIM)
        s.t(lx + 18, 734, f'{g:.1f}'.replace('.', ',') + ' GB', 16, 600)
    s.line(MX, 768, MR, 768); s.t(MX, 804, 'Sedang berjalan', 18, 600); s.t(MR, 804, '3 pekerjaan aktif', 14, 500, DIM, 'end')
    for i, (n, sub) in enumerate([('Dark mode', 'Claude dan server dev'), ('Checkout flow', 'Server dev'), ('Main', 'Database')]):
        x = MX + i * full / 3
        s.badge('branch', x, 826, BLUE, 36); s.circle(x + 33, 829, 5.5, '#FFFFFF'); s.circle(x + 33, 829, 3.5, GREEN)
        s.t(x + 48, 841, n, 15, 600); s.t(x + 48, 859, sub, 12.5, 500, DIM)
    return s

WORK = [('Sedang dikerjakan', BLUE, [('Dark mode', 'web-shop, diubah 12 menit lalu', 'Claude dan server dev sedang jalan', '2,4 GB'), ('Checkout flow', 'travel-blog, diubah 1 jam lalu', 'Server dev sedang jalan', '1,9 GB'), ('Main', 'recipe-app, diubah kemarin', 'Database sedang jalan', '0,9 GB')]),
        ('Selesai, aman dihapus', GREEN, [('Invoice total', 'web-shop, diubah 3 hari lalu', 'Sudah digabung ke versi utama', '1,2 GB'), ('Photo gallery', 'web-shop, diubah 4 hari lalu', 'Sudah digabung ke versi utama', '1,2 GB'), ('Newsletter form', 'web-shop, diubah 6 hari lalu', 'Sudah digabung ke versi utama', '1,3 GB'), ('Product reviews', 'web-shop, diubah 9 hari lalu', 'Sudah digabung ke versi utama', '1,3 GB'), ('Recipe import', 'recipe-app, diubah 9 hari lalu', 'Sudah digabung ke versi utama', '1,1 GB')]),
        ('Perlu dicek dulu', AMBER, [('Search filters', 'recipe-app, diubah 2 hari lalu', '5 file belum disimpan', '1,1 GB'), ('Upgrade deps', 'travel-blog, diubah 47 hari lalu', 'Belum digabung, lama tidak disentuh', '1,6 GB')])]
def pekerjaan():
    s = S(); chrome(s, 'Pekerjaan')
    s.t(MX, 96, '10 pekerjaan terbuka di 3 proyek', 34, 700, ls=-.9)
    s.t(MX, 126, 'Tiap pekerjaan adalah satu salinan proyek yang dibuka untuk satu tugas.', 15, 500, DIM)
    y = 176
    for g, col, rows in WORK:
        s.t(MX, y, g, 15, 700); s.t(MR, y, f'{len(rows)} pekerjaan', 13, 500, DIM, 'end'); y += 14; s.line(MX, y, MR, y, INK, 1.2)
        for n, sub, act, sz in rows:
            s.badge('lock' if col == AMBER else 'check' if col == GREEN else 'branch', MX, y + 11, col, 32); s.t(MX + 46, y + 24, n, 15, 600); s.t(MX + 46, y + 43, sub, 12.5, 500, DIM)
            s.icon('bolt' if col == BLUE else 'check' if col == GREEN else 'clock', 680, y + 18, DEEP[col], 16); s.t(704, y + 32, act, 13.5, 500, DIM); s.t(MR, y + 32, sz, 15, 600, INK, 'end'); y += 54; s.line(MX, y, MR, y)
        y += 38
    return s

def optimalkan():
    s = S(); chrome(s, 'Optimalkan')
    s.t(MX, 96, 'Memori penuh dan meluber ke disk', 34, 700, ls=-.9)
    s.t(MX, 126, 'Saat memori habis, macOS menitipkan isinya ke disk. Itu yang disebut swap, dan itu membuat Mac lambat.', 15, 500, DIM)
    full = MR - MX
    for i, (k, v, c) in enumerate([('Memori terpakai', '9,4 dari 16 GB', INK), ('Swap di disk', '17,5 dari 18,4 GB', RED), ('Cara mengosongkan swap', 'Tutup app berat, atau restart', INK)]):
        x = MX + i * full / 3; s.icon(['chip', 'map', 'power'][i], x, 168, DIM, 15); s.t(x + 22, 180, k, 13, 500, DIM); s.t(x, 208, v, 19, 600, c, ls=-.3)
    top, bot = 250, 400
    for g in (0, 8, 16):
        yy = bot - (bot - top) * g / 16; s.line(MX + 30, yy, MR, yy); s.t(MX + 20, yy + 4, str(g), 12, 500, FAINT, 'end')
    pts = [(MX + 30 + i / 59 * (full - 30), bot - (bot - top) * (9.1 + math.sin(i / 7) * .6 + math.sin(i / 2.3) * .18) / 16) for i in range(60)]
    d = 'M' + 'L'.join(f'{x:.1f} {y:.1f}' for x, y in pts)
    s.path(d + f'L{MR} {bot}L{MX+30} {bot}Z', 'none', 0, '#EEF0F3'); s.path(d, INK, 2); s.circle(pts[-1][0], pts[-1][1], 4.5, INK)
    s.t(MX + 30, 424, '5 menit lalu', 12, 500, FAINT); s.t(MR, 424, 'sekarang, dalam GB', 12, 500, FAINT, 'end')
    y = 478
    for g, note, rows in [('Terbuka tapi sedang tidak dipakai', 'ditutup, bisa dibuka lagi kapan saja', [('Klien API', 'tidak dipakai 3 jam', 520, 1), ('Lembar Kerja', 'tidak dipakai 2 jam', 440, 1), ('Penampil Data', 'tidak dipakai 5 jam', 310, 0)]),
                          ('Ikut menyala saat Mac dinyalakan', 'dimatikan dari daftar otomatis', [('Server Lokal', 'menyala sendiri, jarang dipakai', 780, 1), ('Mesin Database', 'menyala sendiri di latar', 210, 0), ('Daftar Tugas', 'menyala sendiri di latar', 140, 0)])]:
        s.t(MX, y, g, 15, 700); s.t(MR, y, note, 13, 500, DIM, 'end'); y += 14; s.line(MX, y, MR, y, INK, 1.2)
        for n, sub, mb, on in rows:
            s.check(MX, y + 15, on); s.img(n, MX + 26, y + 5, 36); s.t(MX + 70, y + 28, n, 15, 600); s.t(MX + 230, y + 28, sub, 13.5, 500, DIM)
            s.rect(760, y + 20, 160, 6, TRACK, 3); s.rect(760, y + 20, 160 * mb / 780, 6, INK, 3); s.t(MR, y + 28, f'{mb} MB', 15, 600, INK, 'end'); y += 46; s.line(MX, y, MR, y)
        y += 36
    return s

APPC = {'Klien API': '#E8622C', 'Figma': '#7A5AD6', 'Obsidian': '#5B4BB5', 'Docker Desktop': '#2F6FDE', 'Spotify': '#2E8B57', 'Zoom': '#3D7BE0'}
FOLD = [('Application Support', 'Data app', 16, BLUE), ('Caches', 'Cache app', 13, GREEN), ('.android', 'Android', 8.0, AMBER), ('.vscode', 'VS Code', 4.1, AMBER), ('.local', 'Tool terpasang', 3.7, BLUE), ('.claude', 'Claude Code', 3.2, BLUE),
        ('.gradle', 'Gradle', 2.6, GREEN), ('pnpm', 'pnpm', 1.9, GREEN), ('.bun', 'bun', 0.68, AMBER), ('.nvm', 'Node', 0.44, AMBER), ('.npm', 'npm', 0.38, GREEN), ('.cache', 'Cache umum', 0.36, GREEN), ('.config', 'Pengaturan', 0.09, BLUE)]
SUBS = {'Application Support': [('Google Chrome', 5.2), ('Code', 3.9), ('Slack', 2.6), ('Lainnya', 4.3)], 'Caches': [('Google Chrome', 4.8), ('Homebrew', 3.1), ('Xcode tools', 2.2), ('Lainnya', 2.9)], '.android': [('Emulator', 5.6), ('SDK', 2.4)]}
KLASS = {GREEN: 'Aman dibersihkan', AMBER: 'Pilih sendiri', BLUE: 'Hanya dilihat'}
def treemap(items, x, y, w, h, out):
    if len(items) == 1: out.append((items[0], x, y, w, h)); return
    total = sum(i[2] for i in items); acc, k = 0, 0
    while k == 0 or (k < len(items) - 1 and acc + items[k][2] <= total / 2): acc += items[k][2]; k += 1
    f = acc / total
    if w >= h: treemap(items[:k], x, y, w * f, h, out); treemap(items[k:], x + w * f, y, w * (1 - f), h, out)
    else: treemap(items[:k], x, y, w, h * f, out); treemap(items[k:], x, y + h * f, w, h * (1 - f), out)
def jelajah():
    s = S(); chrome(s, 'Jelajah disk')
    s.t(MX, 96, '54,5 GB di folder tersembunyi', 34, 700, ls=-.9)
    s.t(MX, 126, 'Dipindai baru saja. Warna menunjukkan mana yang aman dibersihkan dan mana yang sebaiknya dibiarkan.', 15, 500, DIM)
    out = []; treemap(FOLD, MX, 160, MR - MX, 300, out)
    for (path, n, g, c), x, y, w, h in out:
        s.rect(x, y, w - 3, h - 3, TINT[c], 6)
        tot = sum(f[2] for f in FOLD)
        if w > 70 and h > 44:
            s.t(x + 12, y + h - 30, path, 14, 700); s.t(x + 12, y + h - 13, f'{g:.1f}'.replace('.', ',') + ' GB' + (f', {g / tot * 100:.0f}%' if w > 110 else ''), 12.5, 500, '#4A4C52')
        if w > 110 and h > 80:
            s.folder(x + 12, y + 12, c, 1.1)
            if c == BLUE: s.icon('lock', x + w - 33, y + 11, DEEP[c], 17)
            elif c == GREEN: s.rect(x + w - 34, y + 11, 18, 18, DEEP[c], 5); s.icon('check', x + w - 32, y + 13, '#FFFFFF', 14, 2.2)
            else: s.rect(x + w - 33.5, y + 11.5, 17, 17, '#FFFFFF', 5, DEEP[c], 1.2)
        if w > 150 and h > 200:
            subs = SUBS.get(path, []); yy = y + 52
            for sn, sg in subs:
                s.t(x + 12, yy + 12, sn, 12.5, 500, '#3B3D43'); s.t(x + w - 16, yy + 12, f'{sg:.1f}'.replace('.', ',') + ' GB', 12.5, 500, '#4A4C52', 'end')
                s.rect(x + 12, yy + 20, w - 28, 4, '#FFFFFF', 2); s.rect(x + 12, yy + 20, (w - 28) * sg / g, 4, c, 2); yy += 38
    x = MX
    for c in (GREEN, AMBER, BLUE):
        tot = sum(f[2] for f in FOLD if f[3] == c)
        s.folder(x, 485, c, .62); s.t(x + 24, 497, KLASS[c], 13.5, 600); s.t(x + 156, 497, f'{tot:.1f}'.replace('.', ',') + ' GB', 13.5, 500, DIM); x += 250
    y = 540; s.t(MX, y, 'Folder terbesar', 15, 700); s.t(MR, y, '13 folder', 13, 500, DIM, 'end'); y += 14; s.line(MX, y, MR, y, INK, 1.2)
    for path, n, g, c in FOLD[:6]:
        if c != BLUE: s.check(MX, y + 15, c == GREEN)
        else: s.icon('lock', MX - 1, y + 13, FAINT, 18)
        s.folder(MX + 32, y + 14, c, .84); s.t(MX + 66, y + 28, n, 15, 600); s.t(MX + 206, y + 28, '~/' + ('Library/' if path[0] != '.' else '') + path, 13.5, 500, DIM)
        s.t(700, y + 28, KLASS[c], 13.5, 600, DEEP[c]); s.rect(840, y + 20, 100, 6, TRACK, 3); s.rect(840, y + 20, 100 * g / 16, 6, c, 3)
        s.t(MR, y + 28, f'{g:.1f}'.replace('.', ',') + ' GB', 15, 600, INK, 'end'); y += 46; s.line(MX, y, MR, y)
    return s

def btn(s, x, y, w, label, primary=True, icon=None):
    if primary: s.rect(x, y, w, 40, BRAND, 9)
    else: s.rect(x + .5, y + .5, w - 1, 39, '#FFFFFF', 9, LINE, 1)
    c = '#FFFFFF' if primary else INK
    if icon: s.icon(icon, x + 16, y + 11, c, 18); s.t(x + 42, y + 25, label, 14, 600, c)
    else: s.t(x + w / 2, y + 25, label, 14, 600, c, 'middle')

def note(s, y, ic, txt):
    s.rect(MX, y, MR - MX, 44, RAIL, 10); s.icon(ic, MX + 16, y + 12, DIM, 18); s.t(MX + 44, y + 27, txt, 13.5, 500, DIM)

def group(s, y, title, right):
    s.t(MX, y, title, 15, 700); s.t(MR, y, right, 13, 500, DIM, 'end'); y += 14; s.line(MX, y, MR, y, INK, 1.2); return y

def bersihkan():
    s = S(); chrome(s, 'Bersihkan')
    s.t(MX, 96, '24,3 GB bisa dibebaskan', 34, 700, ls=-.9)
    s.t(MX, 126, 'Semua yang tercentang aman dihapus. Hapus centang kalau ada yang masih mau kamu simpan.', 15, 500, DIM)
    y = group(s, 176, 'Pekerjaan yang sudah selesai', '5 pekerjaan, 6,1 GB')
    for n, sub, sz in [('Invoice total', 'web-shop, digabung 3 hari lalu', '1,2 GB'), ('Photo gallery', 'web-shop, digabung 4 hari lalu', '1,2 GB'), ('Newsletter form', 'web-shop, digabung 6 hari lalu', '1,3 GB'), ('Product reviews', 'web-shop, digabung 9 hari lalu', '1,3 GB'), ('Recipe import', 'recipe-app, digabung 9 hari lalu', '1,1 GB')]:
        s.check(MX, y + 18, True); s.badge('check', MX + 30, y + 9, GREEN, 32)
        s.t(MX + 76, y + 24, n, 15, 600); s.t(MX + 76, y + 43, sub, 12.5, 500, DIM)
        s.t(700, y + 32, 'Salinan dan branch-nya dihapus', 13.5, 500, DIM); s.t(MR, y + 32, sz, 15, 600, INK, 'end'); y += 52; s.line(MX, y, MR, y)
    y = group(s, y + 40, 'File sementara', '5 jenis, 18,2 GB')
    for n, path, sz, g in [('Cache app', '~/Library/Caches', '13,0 GB', 13), ('Gradle', '~/.gradle', '2,6 GB', 2.6), ('pnpm', '~/Library/pnpm', '1,9 GB', 1.9), ('npm', '~/.npm', '0,4 GB', .4), ('Cache umum', '~/.cache', '0,4 GB', .4)]:
        s.check(MX, y + 15, True); s.folder(MX + 34, y + 14, GREEN, .84)
        s.t(MX + 76, y + 28, n, 15, 600); s.t(MX + 210, y + 28, path, 13.5, 500, DIM)
        s.t(700, y + 28, 'Dibuat ulang otomatis', 13.5, 500, DIM); s.rect(880, y + 20, 70, 6, TRACK, 3); s.rect(880, y + 20, 70 * g / 13, 6, GREEN, 3)
        s.t(MR, y + 28, sz, 15, 600, INK, 'end'); y += 44; s.line(MX, y, MR, y)
    note(s, y + 26, 'lock', 'Pekerjaan yang masih berjalan atau punya file belum disimpan tidak pernah muncul di sini.')
    return s

UNI = [('Editor Video', '', 'terakhir dibuka 7 bulan lalu', 1.9, 0.6), ('Emulator HP', '', 'terakhir dibuka 1 tahun lalu', 1.6, 0.3), ('Presentasi', '', 'terakhir dibuka 5 bulan lalu', 0.8, 0.4), ('Perekam Rapat', '', 'terakhir dibuka 4 bulan lalu', 0.5, 0.3)]
USED = [('Browser', '', 'dibuka hari ini', 1.4), ('Editor Kode', '', 'dibuka hari ini', 0.9), ('Terminal', '', 'dibuka hari ini', 0.1)]
def uninstall():
    s = S(); chrome(s, 'Uninstall')
    s.t(MX, 96, '4 app jarang dibuka, 6,4 GB', 34, 700, ls=-.9)
    s.t(MX, 126, 'Tidak ada yang tercentang otomatis. Uninstall ikut membersihkan sisa file app itu.', 15, 500, DIM)
    y = group(s, 176, 'Jarang dipakai', 'diurutkan dari yang terbesar')
    for n, c, sub, a, r in UNI:
        s.check(MX, y + 22, False); s.img(n, MX + 26, y + 8, 44)
        s.t(MX + 80, y + 28, n, 15, 600); s.t(MX + 80, y + 47, sub, 12.5, 500, DIM)
        bw = 150; tot = 2.5
        s.rect(720, y + 25, bw, 8, TRACK, 4); s.rect(720, y + 25, bw * a / tot, 8, VIOLET, 4); s.rect(720 + bw * a / tot + 2, y + 25, bw * r / tot, 8, '#C9BBF0', 4)
        s.t(720, y + 52, f'app {a:.1f} GB, sisa file {r:.1f} GB'.replace('.', ','), 12, 500, FAINT)
        s.t(MR, y + 34, f'{a + r:.1f} GB'.replace('.', ','), 15, 600, INK, 'end'); y += 62; s.line(MX, y, MR, y)
    y = group(s, y + 40, 'Masih dipakai', 'tidak disarankan')
    for n, c, sub, g in USED:
        s.img(n, MX + 27, y + 7, 36)
        s.t(MX + 76, y + 30, n, 15, 600, DIM); s.t(520, y + 30, sub, 13.5, 500, FAINT); s.t(MR, y + 30, f'{g:.1f} GB'.replace('.', ','), 15, 600, DIM, 'end'); y += 50; s.line(MX, y, MR, y)
    note(s, y + 26, 'trash', 'App dan sisa filenya dipindah ke Trash, jadi masih bisa dikembalikan. App bawaan macOS tidak bisa dihapus.')
    return s

def detail():
    s = S(); chrome(s, 'Pekerjaan')
    s.path(f'M{MX + 6} 64l-5 5 5 5', DIM, 1.8); s.t(MX + 16, 74, 'Semua pekerjaan', 14, 500, DIM)
    s.rect(MX, 96, 176, 28, TINT[GREEN], 14); s.icon('check', MX + 10, 101, DEEP[GREEN], 18); s.t(MX + 34, 115, 'Selesai, aman dihapus', 13, 600, DEEP[GREEN])
    s.t(MX, 172, 'Invoice total', 34, 700, ls=-.9); s.t(MX, 200, 'web-shop, diubah 3 hari lalu', 15, 500, DIM)
    s.t(MX, 252, 'Semua perubahan di pekerjaan ini sudah masuk ke versi utama.', 19, 600)
    s.t(MX, 278, 'Menghapusnya tidak menghilangkan apa pun, dan membebaskan 1,2 GB.', 16, 500, DIM)
    # branch graph
    gy, by = 392, 346
    s.rect(MX, 306, MR - MX, 162, RAIL, 12)
    s.line(MX + 40, gy, MR - 40, gy, '#B9BAB5', 3)
    s.path(f'M{MX + 170} {gy}C{MX + 210} {gy} {MX + 220} {by} {MX + 260} {by}L{MX + 460} {by}C{MX + 500} {by} {MX + 510} {gy} {MX + 550} {gy}', GREEN, 3)
    for x in (MX + 80, MX + 170, MX + 330, MX + 550, MX + 650):
        s.circle(x, gy, 7, '#FFFFFF'); s.circle(x, gy, 5, '#6F7177')
    for x in (MX + 290, MX + 360, MX + 430):
        s.circle(x, by, 7, '#FFFFFF'); s.circle(x, by, 5, GREEN)
    s.circle(MX + 550, gy, 9, GREEN); s.icon('check', MX + 544, gy - 6, '#FFFFFF', 12, 2.4)
    s.t(MX + 40, gy + 42, 'Versi utama', 13, 600, DIM); s.t(MX + 290, by - 22, 'Pekerjaan ini, 3 perubahan', 13, 600, DEEP[GREEN])
    s.t(MX + 550, gy + 42, 'Digabung 3 hari lalu', 13, 600, DEEP[GREEN], 'middle')
    # facts
    y = 500
    facts = [('branch', 'Nama branch', 'fix/invoice-total'), ('map', 'Folder', '~/Code/web-shop-invoice'), ('chip', 'Ukuran', '1,2 GB'),
             ('lock', 'Belum disimpan', 'Tidak ada'), ('bolt', 'Yang sedang jalan', 'Tidak ada'), ('clock', 'Dibuat', '12 hari lalu')]
    for i, (ic, k, v) in enumerate(facts):
        x = MX + (i % 3) * (MR - MX) / 3; yy = y + (i // 3) * 70
        s.icon(ic, x, yy - 14, DIM, 16); s.t(x + 24, yy, k, 13, 500, DIM); s.t(x, yy + 26, v, 15, 600)
    s.line(MX, 660, MR, 660)
    btn(s, MX, 690, 150, 'Buka folder', False, 'map'); btn(s, MX + 162, 690, 190, 'Buka di Terminal', False, 'bolt')
    btn(s, MR - 210, 690, 210, 'Masukkan ke rencana', True, 'check')
    return s

def izin():
    s = S(); s.rect(0, 0, W, H, '#FFFFFF')
    s.rect(0, 0, 620, H, RAIL); s.line(620, 0, 620, H)
    for i, c in enumerate(['#FF5F57', '#FEBC2E', '#28C840']): s.circle(26 + i * 20, 26, 6, c)
    s.mark(96, 150, 70); s.t(96, 290, 'Satu izin supaya', 40, 700, ls=-1.2); s.t(96, 338, 'Prune bisa melihat', 40, 700, ls=-1.2); s.t(96, 386, 'seluruh Mac kamu', 40, 700, ls=-1.2)
    s.t(96, 432, 'macOS melindungi folder seperti Documents, Downloads,', 16, 500, DIM)
    s.t(96, 456, 'dan Library. Tanpa izin ini sebagian ukuran tidak terbaca.', 16, 500, DIM)
    y = 520
    for ic, a, b in [('chip', 'Hanya membaca ukuran dan nama', 'Isi file kamu tidak pernah dibuka.'), ('lock', 'Tidak ada yang keluar dari Mac ini', 'Tanpa akun, tanpa server, tanpa pelacakan.'), ('power', 'Bisa dicabut kapan saja', 'Matikan lagi dari System Settings.')]:
        s.badge(ic, 96, y, GREEN, 36); s.t(146, y + 15, a, 15, 600); s.t(146, y + 34, b, 13.5, 500, DIM); y += 64
    # settings mock
    px, py, pw = 700, 170, 660
    s.t(px, py - 24, 'Langkahnya', 14, 600, DIM)
    s.rect(px, py, pw, 330, '#F5F5F2', 14, LINE, 1)
    s.rect(px, py, pw, 46, '#ECECE8', 14); s.rect(px, py + 32, pw, 14, '#ECECE8')
    s.t(px + 20, py + 29, 'System Settings  ›  Privacy & Security  ›  Full Disk Access', 13.5, 600, DIM)
    rows = [('Terminal', 'x', True), ('Prune', None, True), ('Editor Kode', 'x', False)]
    ry = py + 70
    for n, c, on in rows:
        hl = n == 'Prune'
        if hl: s.rect(px + 12, ry - 6, pw - 24, 56, '#FFFFFF', 10, BRAND, 1.5)
        if c: s.img(n, px + 24, ry + 2, 38)
        else: s.rect(px + 28, ry + 6, 30, 30, '#FFFFFF', 8, LINE, 1); s.mark(px + 36, ry + 10, 22)
        s.t(px + 72, ry + 26, n, 15, 600 if hl else 500, INK if hl else DIM)
        tx = px + pw - 74; s.rect(tx, ry + 9, 44, 26, BRAND if (on and hl) else ('#B9BAB5' if on else '#E3E2DC'), 13); s.circle(tx + (31 if on else 13), ry + 22, 10, '#FFFFFF')
        ry += 70
    s.t(px + 28, py + 300, 'Nyalakan tombol di sebelah Prune, lalu kembali ke sini.', 13.5, 500, DIM)
    btn(s, px, 560, 240, 'Buka System Settings', True, 'power')
    s.t(px + 264, 585, 'Lanjut tanpa izin', 14, 600, DIM)
    s.t(px, 640, 'Tanpa izin, Prune tetap jalan dan menghitung folder yang bisa dibaca saja.', 13, 500, FAINT)
    return s

screens = [('00 Logo', logo), ('01 Ringkasan', ringkasan), ('02 Pekerjaan', pekerjaan), ('03 Optimalkan', optimalkan), ('04 Jelajah disk', jelajah), ('05 Bersihkan', bersihkan), ('06 Uninstall', uninstall), ('07 Detail pekerjaan', detail), ('08 Izin pertama', izin)]
steps = []
for i, (name, fn) in enumerate(screens):
    p = os.path.join(HERE, name + '.svg'); open(p, 'w').write(fn().svg())
    steps.append({'command': 'file.import', 'params': {'path': p, 'x': i * (W + 120), 'y': 0}})
steps.append({'command': 'page.setBackground', 'params': {'color': '#E4E4E0'}})
json.dump(steps, open(os.path.join(HERE, 'import.json'), 'w'))
CLI = os.path.expanduser('~/.local/bin/figcraft-cli'); out = os.path.join(HERE, 'prune.figcraft')
r = subprocess.run([CLI, 'run', os.path.join(HERE, 'import.json'), '--out', out], capture_output=True, text=True); print(r.stdout[-900:], r.stderr[-400:])
print(subprocess.run([CLI, 'info', out], capture_output=True, text=True).stdout[-700:])
