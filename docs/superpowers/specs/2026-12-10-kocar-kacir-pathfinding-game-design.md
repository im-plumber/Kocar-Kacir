# Desain Game Navigasi Pathfinding 2D-ke-3D: Kocar-Kacir

**Tanggal:** 2026-12-10  
**Engine Target:** Godot 4.7 (`Forward Plus`, `Jolt Physics`, `d3d12`)  
**Konteks:** Project II Struktur Data (*Kocar-Kacir*) — aplikasi/game navigasi graf antar 8 lokasi kampus ITS.

---

## 1. Tujuan & Latar Belakang (*Intent & Why*)

Game ini adalah tugas **Project II Struktur Data** yang memvisualisasikan pencarian jalur pada graf berbobot secara interaktif dalam dua fase:
1. **Fase 2D (Perencanaan Rute):** Pemain melihat peta graf persis seperti [graph game kocar-kacir.png](../../../graph%20game%20kocar-kacir.png), memilih 1 titik awal dan satu atau beberapa titik tujuan, memilih metode pencarian rute, lalu melihat hasil jalur, urutan kunjungan, jarak tiap ruas, dan total jarak.
2. **Fase 3D (Simulasi Berkendara):** Begitu jalur terbentuk dan pemain memulai perjalanan, scene langsung berpindah ke dunia 3D (tanpa animasi transisi). Pemain menjadi pengendara motor (`WASD`) yang bebas berkendara dengan panduan garis rute statis dan minimap di pojok kiri atas hingga menyelesaikan seluruh jalur.

Pengguna ingin **mendesain lingkungan 3D-nya sendiri** di Godot setelah mendapatkan panduan cara membuatnya, lalu sistem kode mengoordinasikan peta 2D ke dunia 3D buatan pengguna tersebut.

---

## 2. Sasaran, Non-Sasaran, dan Anti-Sasaran

### Sasaran (*Goals*)
- Peta graf 2D menampilkan seluruh **8 lokasi** dan **12 ruas jalan dua arah** beserta tata letak garis ortogonal-membulat dan label jarak yang identik dengan [graph game kocar-kacir.png](../../../graph%20game%20kocar-kacir.png).
- Mendukung 2 mode perutean:
  1. **Sesuai Urutan Pilihan:** Mengunjungi daftar tujuan persis sesuai urutan yang diklik pemain.
  2. **Otomatis (Urutan Diabaikan / Terdekat Berikutnya):** Dari titik saat ini, selalu memilih tujuan tersisa yang paling dekat jarak grafnya terlebih dahulu, lalu mengulangi proses dari titik tersebut sampai semua tujuan dikunjungi.
- Menampilkan hasil perutean secara jelas di 2D: garis rute berwarna di atas peta, urutan kunjungan titik tujuan, jarak per ruas/segmen, dan jarak total (dalam km).
- Perpindahan langsung ke dunia 3D dengan motor yang dikontrol bebas via `WASD`, minimap statis+posisi pemain di pojok kiri atas, garis rute statis di 3D (tidak berubah/re-route meski pemain keluar jalur), dan status selesai ketika pemain menuntaskan seluruh rangkaian titik jalur.
- Menyediakan struktur scene 3D berbasis penanda (`Marker3D`) serta panduan langkah demi langkah bagi pengguna untuk mendesain lingkungan 3D-nya sendiri tanpa harus mengubah kode pathfinding maupun minimap.

### Non-Sasaran (*Non-Goals*)
- *Dynamic re-routing* (seperti GPS Google Maps yang menghitung ulang jalur saat pengguna salah belok).
- Lalu lintas AI, pejalan kaki, sistem skor waktu/kecepatan, atau fisika simulasi balap motor yang kompleks (kopling, gigi, wheelie).
- Editor graf dalam game (node dan bobot graf bersifat tetap mengikuti peta ITS pada gambar).

### Anti-Sasaran (*Anti-Goals*)
- Koordinat 3D yang dikunci secara kaku (*hardcoded*), karena akan membuat pengguna tidak bisa menggeser bangunan, melebarkan jalan, atau membelokkan lintasan saat mendesain dunia 3D.
- Label atau bobot jarak di 2D berbeda dari angka pada [graph game kocar-kacir.png](../../../graph%20game%20kocar-kacir.png).

---

## 3. Batasan (*Constraints*)

- **Engine:** Godot 4.7 dengan Jolt Physics (sesuai `project.godot`).
- **Graf & Bobot:** Hanya ada **8 node** lokasi dan **12 edge tak berarah (dua arah)**. Dua garis yang tampak bercabang di gambar (`Gerbang depan ITS` ke `Asrama ITS`/`K1 Mart`, serta `Manarul`/`Tower 1` ke `Kantin Pusat`) adalah representasi visual dari **edge langsung** antara dua node terkait, bukan node persimpangan tambahan.
- **Perilaku Garis Rute 3D:** Garis rute di dunia 3D dan di minimap harus bersifat **statis** setelah terbentuk di fase 2D; tidak berubah bentuk atau menghitung ulang berdasarkan posisi pemain.
- **Kontrol & Kamera:** Motor dikontrol dengan `WASD`, bebas berbelok dan menyetir ke mana saja di area 3D yang memiliki kolisi lantai/jalan.

---

## 4. Pendekatan yang Dipertimbangkan (*Approaches*)

1. **Pendekatan 1: Dunia 3D Berbasis Penanda / `Marker3D` (Dipilih)**
   - *Cara kerja:* Scene dunia 3D menyediakan 8 node `Marker3D` bernama baku untuk masing-masing lokasi (dan penanda belokan opsional per ruas bila pengguna membuat jalan 3D yang berkelok). Sistem membaca posisi `Marker3D` saat scene dimuat untuk: (a) meletakkan motor di titik awal, (b) membentuk garis rute statis di 3D dan checkpoint, serta (c) memetakan koordinat dunia `(X, Z)` pemain ke minimap 2D.
   - *Alasan dipilih:* Memberi kebebasan penuh bagi pengguna untuk mendesain gedung, lebar jalan, belokan, dan skala dunia 3D sendiri tanpa merusak sinkronisasi 2D ↔ 3D.
2. **Pendekatan 2: Koordinat Baku Terkunci (Skala 2D → 3D Tetap)** *(Ditolak)*
   - *Trade-off:* Tidak butuh penanda di 3D, tetapi sangat kaku; menggeser satu gedung atau melebarkan jalan di 3D langsung membuat garis rute dan minimap meleset.
3. **Pendekatan 3: Dunia 3D Dibuat Otomatis oleh Kode** *(Ditolak)*
   - *Trade-off:* Cepat jadi, tetapi bertentangan langsung dengan keinginan pengguna untuk mendesain lingkungan 3D-nya sendiri.

---

## 5. Spesifikasi Data & Sistem

### 5.1. Data Graf (8 Node, 12 Edge Dua Arah)

| ID Node | Nama Tampilan | Posisi Relatif di Peta 2D |
|---|---|---|
| `gerbang_its` | Gerbang depan ITS | Kiri atas |
| `manarul` | Manarul | Tengah atas |
| `kantin_pusat` | Kantin Pusat | Kanan atas |
| `asrama_its` | Asrama ITS | Kiri bawah |
| `k1_mart` | K1 Mart | Tengah kiri bawah |
| `tower_1` | Tower 1 | Tengah kanan |
| `tower_2` | Tower 2 | Kanan tengah |
| `kkp` | KKP | Kanan bawah |

Daftar edge dua arah (bobot dalam kilometer):
1. `gerbang_its` ↔ `manarul` = `0.95` km
2. `gerbang_its` ↔ `asrama_its` = `1.4` km
3. `gerbang_its` ↔ `k1_mart` = `1.0` km
4. `manarul` ↔ `kantin_pusat` = `0.6` km
5. `manarul` ↔ `tower_1` = `0.5` km
6. `kantin_pusat` ↔ `tower_1` = `0.14` km
7. `kantin_pusat` ↔ `tower_2` = `0.55` km
8. `asrama_its` ↔ `k1_mart` = `0.65` km
9. `k1_mart` ↔ `tower_1` = `0.24` km
10. `k1_mart` ↔ `kkp` = `0.9` km
11. `tower_1` ↔ `tower_2` = `0.45` km
12. `tower_2` ↔ `kkp` = `0.65` km

### 5.2. Logika Pencarian Rute (*Greedy Algorithm* & *Pathfinding*)

Sesuai ketentuan tugas *Greedy Algorithm*, sistem menggunakan dua lapis pendekatan *greedy* yang aman untuk graf berbobot:

- **Jarak Terpendek Antar Dua Node — Dijkstra (*Greedy Shortest Path*):** Karena tidak semua pasangan lokasi terhubung langsung oleh 1 garis, perpindahan dari node `A` ke node `B` dihitung menggunakan **algoritma Dijkstra** (yang merupakan bagian dari keluarga *Greedy Algorithm* karena selalu memilih simpul dengan jarak akumulatif terkecil terlebih dahulu) pada graf berbobot di atas untuk menghasilkan urutan node lintasan `[A, ..., B]` dan total bobot jaraknya.
- **Mode 1 — Sesuai Urutan Pilihan:**
  - Pemain memilih `start` dan daftar terurut `[dest_1, dest_2, ..., dest_n]`.
  - Sistem menyambungkan `start → dest_1`, `dest_1 → dest_2`, ..., `dest_{n-1} → dest_n` masing-masing via Dijkstra.
- **Mode 2 — Otomatis (Terdekat Berikutnya / *Greedy Nearest-Neighbor*):**
  - Pemain memilih `start` dan himpunan tujuan `{dest_1, ..., dest_n}` (urutan klik diabaikan dalam perhitungan).
  - Mulai dari `current = start`: secara *greedy* hitung jarak Dijkstra dari `current` ke seluruh tujuan yang belum dikunjungi, pilih tujuan dengan jarak graf terkecil (jika seri, pilih sesuai urutan abjad ID node agar deterministik), catat segmen Dijkstra-nya, set `current = tujuan_terpilih`, tandai sudah dikunjungi, dan ulangi hingga semua tujuan habis.
- **Aturan Input Pilihan (Keputusan Desainer):**
  - Titik awal hanya 1 node (tidak boleh kosong).
  - Minimal 1 titik tujuan harus dipilih; satu node tidak dapat dipilih ganda sebagai tujuan (klik ulang pada node tujuan yang sudah terpilih akan membatalkan pilihannya), dan titik awal tidak dipilih sebagai tujuan langsung (meski tetap boleh dilewati sebagai node perantara oleh Dijkstra bila jalur terpendek melewatinya).
- **Keluaran Rute:**
  - Daftar node yang dilewati secara berurutan (`full_node_path`), daftar segmen/ruas antar node yang dilewati beserta jaraknya masing-masing, urutan kunjungan tujuan yang dipilih, dan jarak total (`km`).

### 5.3. Fase 2D: Peta & Antarmuka Pemilihan

- **Visual Peta:** Dibangun memakai komponen 2D Godot (`Control` / `Line2D` / `Panel` dengan gaya garis siku-membulat yang persis mengikuti proporsi dan label [graph game kocar-kacir.png](../../../graph%20game%20kocar-kacir.png)), bukan sekadar menampilkan gambar statis mentah, agar node bisa diklik, disorot, dan garis rute bisa diwarnai per segmen dengan rapi. *(Opsional referensi visual: posisi kotak dan belokan garis disalin presisi dari gambar asli).*
- **Alur Interaksi UI 2D:**
  1. Klik node pada peta (atau melalui panel kontrol) untuk menetapkan **Titik Awal** lalu **Titik Tujuan** (memiliki badge status jelas: misalnya hijau untuk Awal, nomor urut `1, 2, 3...` atau tanda centang di Mode Otomatis untuk Tujuan).
  2. Pilih mode perutean: `Sesuai Urutan` vs `Otomatis (Terdekat)`.
  3. Klik **Cari Rute** (atau pembaruan otomatis) untuk menampilkan:
     - Garis rute berwarna di atas peta (dan panah/indikator arah atau penomoran langkah bila ada ruas yang dilewati dua kali).
     - Panel ringkasan berisi: **Urutan Kunjungan Tujuan**, **Daftar Jarak Tiap Ruas** (contoh: `Gerbang depan ITS → K1 Mart : 1,00 km`), dan **Total Jarak**.
  4. Tombol **Mulai Berkendara (3D)** aktif setelah rute valid terbentuk; menekan tombol ini langsung mengganti scene ke dunia 3D tanpa animasi transisi.

### 5.4. Fase 3D: Gameplay Motor, Rute Statis, Minimap & Kondisi Selesai

- **Pemain Pemotor (`WASD`):**
  - Menggunakan `CharacterBody3D` (atau controller motor arcade yang stabil di Jolt Physics) dengan model/placeholder motor sederhana dan kamera *third-person* mengikuti dari belakang.
  - `W` = gas maju, `S` = rem/mundur pelan, `A` / `D` = belok kiri/kanan.
  - Motor bebas dikemudikan ke mana saja di dunia 3D yang memiliki lantai/jalan berkolisi.
- **Garis Rute Statis 3D:**
  - Saat scene 3D dimuat, sistem membaca `full_node_path` hasil fase 2D dan mengambil posisi dunia dari `Marker3D` setiap node (serta `Marker3D` titik bantu belokan jalan jika disediakan pengguna untuk pasangan node tertentu).
  - Rute digambar secara statis di atas permukaan jalan (misalnya mesh pita/garis bercahaya dengan sedikit offset ketinggian `y + 0.08` agar tidak z-fighting). Garis ini **tidak pernah berubah** selama permainan berlangsung.
- **Penyelesaian Jalur (*Checkpoint* Berurutan):**
  - *(Keputusan Desainer)* Karena pemain bebas berkendara tetapi permainan hanya selesai setelah pemain "selesai mengikuti jalur", sistem memasang **checkpoint berurutan** (`Area3D`) untuk setiap langkah pada `full_node_path` (dari langkah ke-1 setelah start hingga tujuan terakhir, termasuk titik perantara di sepanjang rute).
  - Hanya checkpoint aktif saat ini (langkah berikutnya dalam urutan rute) yang memicu progres; jika pemain keluar jalur atau memotong langsung ke tujuan akhir tanpa melewati checkpoint sebelumnya, progres belum selesai sampai ia melewati checkpoint yang sedang dituju secara berurutan. Penanda visual (misal pilar cahaya/cincin) menandai checkpoint aktif dan tujuan berikutnya agar mudah dilihat pemotor.
  - Saat checkpoint terakhir tercapai, muncul panel selesai (*Route Completed*) dengan ringkasan rute & tombol kembali ke Peta 2D atau ulangi perjalanan.
- **Minimap Pojok Kiri Atas:**
  - Terpasang di pojok kiri atas layar (`SubViewport` top-down atau widget peta 2D sinkron yang memetakan koordinat `(X, Z)` dari posisi 8 `Marker3D` + posisi motor).
  - Menampilkan peta graf/lokasi, **garis rute statis**, posisi & arah hadap motor secara *real-time*, serta penanda titik tujuan yang tersisa.
  - Menggunakan pemetaan transformasi dari posisi `Marker3D` di 3D (bounding box atau *least-squares affine/bilinear* dari 8 marker terhadap posisi 2D graf) memastikan walau pengguna menggeser lokasi di dunia 3D, ikon motor di minimap tetap akurat! *(Catatan implementasi untuk builder: `SubViewport` kamera ortografik top-down di 3D yang merender layer peta jalan + garis rute statis + ikon motor dari atas jauh lebih tahan terhadap tata letak jalan 3D bebas apa pun daripada memaksa proyeksi balik ke gambar 2D lama; pilihan teknis ini diserahkan ke builder selama tampilan minimap memuat lokasi, rute statis, dan posisi motor di pojok kiri atas).*

### 5.5. Kontrak Koordinasi 2D ↔ 3D & Panduan Desain Lingkungan 3D

Untuk memudahkan pengguna mendesain lingkungan 3D di Godot Editor:
- Disediakan scene siap pakai (mis. `res://scenes/world_3d/campus_world.tscn`) yang sudah berisi:
  - Grup `LocationMarkers` berisi tepat **8 `Marker3D`** dengan nama node persis sesuai ID (`gerbang_its`, `manarul`, `kantin_pusat`, `asrama_its`, `k1_mart`, `tower_1`, `tower_2`, `kkp`) yang diletakkan di tata letak awal proporsional dan di atas lantai jalan dasar agar game langsung bisa dimainkan.
  - Grup opsional `RoadWaypoints` di mana pengguna dapat menaruh `Node3D` pasangan ruas (misalnya `gerbang_its__k1_mart` dengan anak `Marker3D` berurutan) apabila jalan 3D yang dibuatnya berbelok/melengkung agar garis rute statis 3D mengikuti kelokan jalan, bukan menembus gedung.
  - Area `EnvironmentGeometry` tempat pengguna bebas membangun jalan, gedung kampus, trotoar, pohon, atau mengimpor model `.glb` dari Blender dengan `StaticBody3D`/`CSG` *Use Collision = true*.
- Disediakan dokumen panduan terpisah dalam Bahasa Indonesia (`docs/panduan-desain-3d.md`) yang mengajarkan langkah demi langkah di Godot Editor:
  1. Cara membuka scene `campus_world.tscn` dan menavigasi viewport 3D.
  2. Cara membuat jalan dan bangunan memakai `CSGBox3D` / `GridMap` / impor `.glb` beserta cara mengaktifkan kolisi agar motor tidak jatuh atau tembus tembok.
  3. Cara menggeser 8 `Marker3D` lokasi agar cocok dengan bangunan/jalan buatan pengguna (tanpa mengganti nama node-nya).
  4. Cara menambahkan `Marker3D` titik belokan di `RoadWaypoints` jika jalan antar dua lokasi dibuat berbelok.
  5. Cara uji coba langsung dari Peta 2D → 3D.

---

## 6. Yang Diserahkan ke Implementer (*What's Left to the Builder*)

- Struktur direktori kode (`scripts/`, `scenes/`, `resources/`) dan konvensi autoload/data transfer antar scene 2D → 3D.
- Implementasi visual presisi peta 2D (koordinat piksel & titik kontrol kurva ortogonal) yang menyalin [graph game kocar-kacir.png](../../../graph%20game%20kocar-kacir.png).
- Penyetelan parameter fisika/rasa kendara motor (`max_speed`, `acceleration`, `turn_speed`, kamera *smooth follow*).
- Pemilihan implementasi minimap (misalnya `SubViewport` kamera top-down pada layer minimap vs kanvas 2D terproyeksi) selama minimap berada di pojok kiri atas dan tetap akurat mengikuti desain lingkungan 3D pengguna.
- Desain detail shader/material garis rute statis 3D, penanda checkpoint aktif, dan HUD ringkas di layar 3D.
