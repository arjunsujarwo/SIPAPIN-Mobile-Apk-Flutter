# Programming Lab: panduan gameplay dan verifikasi

Panduan ini mencakup Programming Lab mandiri. Kategori arena lain tetap memakai implementasi yang sudah ada.

## Audit dan keputusan implementasi

Fondasi awal yang dipakai ulang adalah autentikasi siswa/admin, navigasi mandiri tanpa enrollment, repository misi/progres, XP idempoten, grid animasi, serta pause/step/reset. Simulator lama hanya memahami empat string perintah dan belum memodelkan rintangan, koleksi, atau kontrol bersarang.

Program sekarang berupa AST dengan tipe blok, parameter, isi, dan cabang alternatif. Rendering workspace, interpreter, serta generator kode dipisahkan. Interpreter memvalidasi seluruh cabang sebelum bergerak; PostgreSQL memeriksa AST kembali menggunakan aturan papan dan batas eksekusi yang sama. Solusi terakhir yang berhasil disimpan terpisah dari rekor historis jumlah blok/instruksi dan XP kumulatif.

Nomor kurikulum 1–5 terpisah dari nomor level global yang sudah unik di database. Misi baru ditambahkan setelah level yang ada; nomor dan progres misi lama tidak diganti. Editor menolak input level duplikat melalui aturan database yang sudah ada.

## Berkas implementasi

- Baru: [programming_program.dart](../lib/features/games/domain/programming_program.dart) untuk AST, papan, dan generator tiga bahasa; [programming_engine.dart](../lib/features/games/domain/programming_engine.dart) untuk interpreter dan pencarian rute terbatas; [programming_workspace.dart](../lib/features/games/presentation/widgets/programming_workspace.dart) untuk workspace interaktif.
- Diubah: [programming_lab_screen.dart](../lib/features/games/presentation/screens/programming_lab_screen.dart), [arena_repository.dart](../lib/features/games/presentation/screens/arena_repository.dart), serta editor Programming Lab pada [arena_admin_screen.dart](../lib/features/games/presentation/screens/arena_admin_screen.dart).
- Backend baru: [migrasi interpreter](../supabase/migrations/20261025020000_programming_lab_interpreter.sql), [tes PostgreSQL](../supabase/tests/programming.test.mjs), dan [smoke test proyek terhubung](../supabase/tests/programming_smoke.sql).
- Tes baru: [interpreter dan code preview](../test/programming_engine_test.dart), [parity](../test/programming_parity_test.dart), [fixture bersama](../test/fixtures/programming_cases.json), dan [workspace](../test/programming_workspace_test.dart). Tes layar siswa dan admin yang sudah ada diperluas pada [programming_lab_screen_test.dart](../test/programming_lab_screen_test.dart) dan [arena_admin_screen_test.dart](../test/arena_admin_screen_test.dart).
- Dokumentasi: panduan ini dan bagian Programming Lab pada [README.md](../README.md).

## Persiapan

1. Jalankan seluruh migrasi Supabase sesuai urutannya, termasuk migrasi Programming Lab terstruktur yang ditambahkan setelah migrasi arena lama. Gunakan proyek Supabase pengembangan yang sudah ditautkan; periksa perubahan SQL sebelum menerapkannya ke produksi.
2. Jalankan aplikasi dengan konfigurasi Supabase yang biasa digunakan proyek. Masuk sebagai siswa aktif. Pendaftaran kursus tidak diperlukan untuk membuka arena mandiri.
3. Buka **Arena Game → Programming Lab**. Lima misi kurikulum baru dimulai dari **Mulai dari urutan**. Misi lama tetap tersedia dan nomor level globalnya dapat berbeda antar instalasi.
4. Pilih karakter. Pilihan ini tidak mengubah aturan gerak atau solusi.

## Menyusun dan menjalankan program

- Ketuk area **Program utama**, lalu ketuk blok di **Palet blok perintah**. Pada desktop, blok juga dapat diseret dari palet ke area program.
- Geser blok menggunakan pegangan, atau gunakan tombol naik/turun. Tombol silang menghapus satu blok beserta isinya. **Bersihkan** mengosongkan workspace.
- Setelah menambahkan **Ulangi**, **Selama**, **Jika**, atau **Jika / jika tidak**, pilih area isinya sebelum menambahkan blok anak. Untuk conditional dua cabang, area **Jika benar** dan **Jika tidak** terpisah.
- **Jalankan** mengeksekusi blok sesuai urutan dan menyorot blok aktif. **Jeda** menahan animasi; **Jalankan/Lanjutkan** melanjutkan dari posisi terakhir. **Satu langkah** mengeksekusi satu perintah atau satu pemeriksaan kontrol. **Hentikan** membatalkan sesi eksekusi. **Reset posisi** mengembalikan karakter ke awal tanpa menghapus program.
- Gerak maju mengambil permata secara otomatis. Menyentuh bendera saja belum cukup: seluruh permata harus terkumpul, blok wajib harus dijalankan, dan program harus berakhir di tujuan tanpa tabrakan.
- Pilih **Python**, **Dart**, atau **PHP** untuk melihat terjemahan AST yang sama. **Salin kode** menyalin pratinjau. Pratinjau ini menjelaskan algoritma dengan API robot; aplikasi menjalankan interpreter blok, bukan kode arbitrer.

## Lima misi dari awal sampai berhasil

Koordinat ditulis `(X,Y)` dengan `(0,0)` di kiri atas. Semua misi berikut dimulai menghadap utara. `Maju` berarti satu petak; belok hanya mengubah arah.

### 1. Mulai dari urutan

Robot mulai di `(0,4)`; bendera berada di `(0,1)`.

1. Pilih **Program utama**.
2. Tambahkan **Maju**, **Maju**, **Maju**.
3. Tekan **Satu langkah** sekali. Robot berpindah ke `(0,3)`.
4. Tekan **Jalankan** untuk menyelesaikan dua gerakan berikutnya.
5. Pastikan status berhasil muncul dan progres tersimpan sebelum memilih **Misi berikutnya**.

### 2. Jalur bebas hambatan

Robot mulai di `(0,4)`, bendera di `(2,2)`. Rintangan berada di `(0,3)`, `(1,3)`, dan `(3,3)`.

1. Susun **Belok kanan → Maju → Maju → Belok kiri → Maju → Maju**.
2. Jalankan. Robot melewati bagian bawah rintangan, lalu naik melalui kolom `X=2` ke bendera.
3. Untuk memeriksa deteksi rintangan, coba program berisi **Maju** saja dari posisi awal. Robot harus tetap pada petak awal dan menjelaskan tabrakan. Setelah itu susun kembali solusi dan jalankan.

### 3. Kumpulkan tiga kristal

Robot mulai di `(0,4)`, bendera di `(3,1)`. Kristal berada di `(0,3)`, `(0,1)`, dan `(3,1)`. Rintangan menghalangi jalan pintas.

1. Susun **Maju → Maju → Maju → Belok kanan → Maju → Maju → Maju**.
2. Jalankan. Penghitung permata berubah dari `0/3` menjadi `3/3`.
3. Pastikan kristal pada petak tujuan ikut terambil sebelum penyelesaian dinilai berhasil.

### 4. Ulangi pola langkah

Robot mulai di `(0,4)`, bendera di `(4,0)`. Misi mewajibkan blok **Ulangi** dengan batas lima blok workspace, termasuk blok anak.

1. Tambahkan **Ulangi** pada program utama.
2. Ubah jumlah pengulangan menjadi **4** menggunakan tombol tambah.
3. Pilih **Isi pengulangan 1**.
4. Tambahkan **Maju → Belok kanan → Maju → Belok kiri** sebagai empat blok anak.
5. Jalankan. Robot membuat empat pola tangga; total workspace berisi lima blok.
6. Periksa kode Python/Dart/PHP: masing-masing harus menampilkan loop dengan empat iterasi dan empat perintah dalam isi loop.

### 5. Labirin dengan keputusan

Jalur yang dapat dilewati adalah kolom paling kiri dan baris paling atas. Robot mulai di `(0,4)`; bendera dan satu kristal berada di `(4,0)`. Misi mewajibkan **Selama** dan **Jika / jika tidak**, dengan batas lima blok.

1. Tambahkan **Selama** pada program utama. Pilih kondisi **Masih ada permata**.
2. Pilih isi pengulangan tersebut, lalu tambahkan **Jika / jika tidak**.
3. Atur kondisi conditional menjadi **Jalan di depan bebas**.
4. Pilih **Jika benar** dan tambahkan **Maju**.
5. Pilih **Jika tidak** dan tambahkan **Belok kanan**.
6. Jalankan. Robot naik ke `(0,0)`, mendeteksi batas papan, berbelok kanan, lalu bergerak menuju `(4,0)`. Pengambilan kristal terakhir membuat kondisi loop salah dan menghentikan program dengan sukses.
7. Periksa pratinjau tiga bahasa: `while` memuat `if/else` dengan struktur bersarang yang sama.

## Verifikasi progres, pembatalan, dan kegagalan

1. Selesaikan satu misi dan catat total XP. Keluar dari Programming Lab, lalu buka kembali: tanda selesai, rekor blok, dan program solusi tersimpan harus tersedia. Gunakan **Muat program tersimpan** untuk memulihkan susunan blok.
2. Jalankan solusi misi yang sama lagi. Misi tetap berhasil, rekor dapat membaik, tetapi total XP tidak bertambah kedua kali.
3. Ketika animasi berjalan, tekan **Jeda** dan tunggu. Posisi harus tetap. Lanjutkan, lalu tekan **Hentikan**: tidak boleh ada gerakan tertunda setelah penghentian.
4. Tekan **Jalankan** berulang selama eksekusi. Hanya satu sesi boleh berjalan. Buka halaman lain saat robot bergerak: tidak boleh muncul error `setState after dispose`.
5. Pada pratinjau admin, letakkan robot di tengah papan terbuka, dengan keempat petak tetangga bebas. Buat loop **Selama → Jalan di depan bebas** dengan isi yang hanya berbelok di tempat. Eksekusi harus berhenti dengan pesan batas iterasi/instruksi, bukan membekukan aplikasi.
6. Uji gagal simpan dengan memutus jaringan setelah misi dimuat dan sebelum menyelesaikan program. Hasil tidak boleh berpura-pura tersimpan. Sambungkan jaringan dan gunakan **Simpan hasil**; XP tetap hanya diberikan satu kali.
7. Uji pada jendela sempit dan ponsel. Workspace dapat digulir; palet dapat diketuk tanpa menggunakan drag-and-drop; label dan kontrol tidak meluap.

## Mengelola misi sebagai admin

1. Masuk sebagai admin, buka **Kelola Arena Game**, lalu pilih **Edit & pratinjau** atau **Tambah misi**.
2. Atur lebar/tinggi papan, posisi, arah robot, instruksi, nomor level, dan XP. Pilih alat **Titik mulai**, **Tujuan**, **Rintangan**, **Item**, atau **Hapus petak**, lalu ketuk papan.
3. Rintangan tidak dapat menutupi posisi awal, tujuan, atau item. Item boleh berada pada bendera. Mengetuk kembali rintangan/item yang sama menghapusnya. Koordinat di luar papan, tumpang tindih yang tidak sah, dan tujuan/item yang tidak dapat dicapai ditolak saat menyimpan.
4. Pilih blok yang diizinkan dan blok yang wajib dijalankan. Atur batas workspace. Buka **Batas eksekusi dan animasi** untuk mengubah batas instruksi, iterasi loop, kedalaman blok, dan jeda animasi.
5. **Uji solusi misi** mencari jalur yang melewati semua item dan menghindari rintangan. Untuk misi dengan batas blok atau kontrol wajib, hasil ini ditandai sebagai panduan jalur; hasil jalur tidak mengklaim bahwa AST kontrol sudah terbukti benar.
6. Gunakan **Mainkan pratinjau** untuk menyusun program dengan aturan misi sebenarnya sebelum publikasi. Mode pratinjau memakai interpreter yang sama, tidak menulis progres siswa, dan tidak memberikan XP.
7. Simpan sebagai draf atau publikasikan. Duplikasi mempertahankan seluruh konfigurasi Programming Lab dan membuat misi baru berstatus draf. Progres lama tidak dihapus saat misi dipindahkan ke draf.

## Pemeriksaan otomatis

Jalankan dari akar proyek:

```sh
flutter analyze
flutter test
npm run test:arena
```

Tes Flutter memeriksa interpreter, pergerakan, tabrakan, pengambilan item, nested control flow, batas eksekusi, kode tiga bahasa, workspace, kontrol sesi, editor admin, serta penyimpanan melalui repository tiruan. Tes database memakai database sementara untuk memeriksa validasi program dan pemberian XP di server; hasil ini tidak membuktikan migrasi sudah diterapkan pada proyek Supabase aktif.

Setelah migrasi diterapkan ke proyek terhubung, verifikasi kelima misi, penyimpanan AST, tabrakan, XP idempoten, dan hak admin menggunakan:

```sh
npx supabase db query --linked --file supabase/tests/programming_smoke.sql
```

Smoke test menggunakan akun siswa/admin aktif yang sudah ada dan membatalkan seluruh perubahan percobaan dengan ROLLBACK. Tidak ada akun uji atau progres percobaan yang ditinggalkan.

## Hasil verifikasi implementasi

- Pemeriksaan terakhir Flutter analyzer selesai dengan **No issues found**.
- Seluruh **238 tes Flutter lulus**, dijalankan dengan concurrency 1. Ini mencakup drag-and-drop lintas container, tap placement, conditional dua cabang, pause/stop/reset, koleksi, code preview, urutan kurikulum, dan gameplay UI misi kelima sampai simpan/pulihkan AST.
- Seluruh **46 tes database lulus**, termasuk 15 fixture bersama yang membandingkan posisi, arah, koleksi, instruksi, tabrakan, dan keberhasilan Dart/PostgreSQL.
- Migrasi interpreter telah diterapkan ke proyek Supabase terhubung. Smoke test langsung kelima misi, penyimpanan program, XP idempoten, rintangan, privasi helper, dan update admin berhasil. Semua penulisan percobaan dibatalkan; satu progres lama tetap utuh. Saat pemeriksaan tersedia lima misi kurikulum dan delapan misi Programming Lab lama.
- Kode dan konfigurasi kategori lain tidak diubah pada pengembangan ini.
