# Panduan Mendesain Lingkungan 3D — Kocar-Kacir (Godot 4.7)

Dokumen ini menjelaskan cara mendesain dunia kampus 3D kamu sendiri di Godot sehingga sistem peta 2D, garis rute statis, motor (`WASD`), *checkpoint*, dan minimap pojok kiri atas langsung tersinkron otomatis tanpa perlu mengubah kode.

---

## 1. Kenali Struktur Scene 3D

Buka scene **`res://scenes/world_3d/campus_world.tscn`** di Godot Editor. Di panel *Scene* (kiri atas), fokus ke tiga folder utama ini:

- **`EnvironmentGeometry`**: Tempat kamu bebas mendesain tanah, jalan raya, trotoar, gedung kampus, gerbang, pohon, atau memasukkan aset 3D dari Blender (`.glb`).
- **`LocationMarkers`**: Berisi **8 node `Marker3D`** yang menjadi jangkar koordinasi antara peta 2D dan dunia 3D:
  - `gerbang_its` (Gerbang depan ITS)
  - `manarul` (Manarul)
  - `kantin_pusat` (Kantin Pusat)
  - `asrama_its` (Asrama ITS)
  - `k1_mart` (K1 Mart)
  - `tower_1` (Tower 1)
  - `tower_2` (Tower 2)
  - `kkp` (KKP)
- **`RoadWaypoints`**: *(Opsional)* Tempat menaruh titik belokan jika jalan 3D antara dua lokasi kamu buat berkelok atau membentuk huruf L.

> **Aturan emas:** Kamu bebas menggeser posisi ke-8 `Marker3D` di dalam `LocationMarkers`, tetapi **jangan mengganti nama node-nya** dan **jangan menghapus salah satunya**.

---

## 2. Mendesain Jalan & Gedung di `EnvironmentGeometry`

Kamu boleh menghapus kotak-kotak gedung bawaan di `EnvironmentGeometry` (selain `Ground`, atau ganti `Ground` dengan jalan buatanmu sendiri).

### Cara A: Memakai Bentuk Dasar Godot (`CSGBox3D`)
1. Klik kanan **`EnvironmentGeometry`** → **Add Child Node** → pilih **`CSGBox3D`**.
2. Atur ukuran (`Size` di Inspector) untuk membuat jalan aspal, trotoar, atau blok gedung.
   - *Patokan ukuran:* 1 unit Godot = 1 meter. Lebar jalan yang nyaman untuk motor sekitar **`8` – `12` meter**, dan tinggi motor sekitar `1.5` meter.
3. **Wajib:** Di Inspector `CSGBox3D`, centang **`Use Collision = ON`** pada bagian *CSGShape3D* agar motor bisa berjalan di atasnya dan tidak menembus tembok gedung.
4. Untuk memberi warna/tekstur, buka bagian **Material** di Inspector → pilih **New StandardMaterial3D** → atur **Albedo → Color**.

### Cara B: Mengimpor Model 3D dari Blender / Aset `.glb`
1. Simpan file `.glb` / `.gltf` ke dalam folder proyek (misal `res://assets/models/`).
2. Tarik (*drag*) file tersebut dari *FileSystem* ke dalam node **`EnvironmentGeometry`** di viewport 3D.
3. Pastikan lantainya punya kolisi: pilih `MeshInstance3D` objek jalan/gedung → di menu atas viewport 3D klik **Mesh → Create Trimesh Static Body** (atau **Create Convex Collision Sibling**).
4. Biarkan **`Collision Layer`** jalan dan gedung tetap di **Layer `1`** (bawaan Godot), karena motor mendeteksi lantai & tembok pada Layer `1`.

---

## 3. Menyesuaikan Posisi 8 Titik Lokasi (`LocationMarkers`)

Setelah gedung dan jalan selesai kamu tata:
1. Buka folder **`LocationMarkers`** di panel *Scene*.
2. Pilih satu per satu `Marker3D` (misal `gerbang_its`, `manarul`, dst.) lalu geser di viewport 3D (tekan shortcut `W` di editor untuk alat geser) tepat ke **atas permukaan jalan di depan gedung tujuan tersebut**.
3. Pastikan:
   - Posisi **`Y`** marker tepat di permukaan jalan (misalnya `Y = 0` kalau permukaan atas jalanmu berada di ketinggian `0`), karena di titik itu motor akan spawn dan pita garis rute statis akan digambar (`Y + 0.08`).
   - Marker tidak terpendam di dalam gedung yang berkolisi, supaya motor bisa melewati *checkpoint* (radius 5,5 meter di sekitar marker).
4. Kamu boleh mengubah atau menyembunyikan anak `Label3D` di bawah tiap marker kalau ingin tampilan 3D lebih bersih saat dimainkan (minimap dan sistem *checkpoint* hanya membaca posisi `Marker3D`-nya).

---

## 4. (Opsional) Membuat Garis Rute Mengikuti Jalan Berkelok (`RoadWaypoints`)

Secara default, garis rute statis 3D menarik garis lurus dari satu `Marker3D` ke `Marker3D` berikutnya. Jika di desain 3D-mu jalan antara dua lokasi berbelok (contoh: jalan dari `gerbang_its` ke `k1_mart` turun dulu lalu belok kanan, persis seperti di gambar 2D):

1. Klik kanan **`RoadWaypoints`** → **Add Child Node** → pilih **`Node3D`**.
2. Namai node tersebut persis dengan format **`<id_awal>__<id_tujuan>`** (memakai **dua garis bawah `__`**), misalnya:
   - `gerbang_its__k1_mart`
   - `manarul__tower_1`
   - `asrama_its__k1_mart`
3. Klik kanan node pasangan tersebut → **Add Child Node** → tambahkan beberapa **`Marker3D`** berurutan dari `<id_awal>` menuju `<id_tujuan>` di setiap tikungan jalan (misal `Tikungan1`, `Tikungan2`).
4. **Cukup buat satu arah saja:** Jika pemain nanti berjalan arah sebaliknya (`k1_mart` ke `gerbang_its`), sistem otomatis membalik urutan titik belokan tersebut.

---

## 5. Cara Menguji Desain 3D-mu

- **Tes seluruh alur (2D → 3D):** Tekan **`F5`** (*Run Project*). Pilih titik awal, titik tujuan, dan mode di peta 2D, klik **Cari Rute**, lalu klik **Mulai Berkendara (3D)**.
- **Tes cepat lingkungan 3D saja:** Saat membuka `campus_world.tscn` di editor, tekan **`F6`** (*Run Current Scene*). Kamu bisa langsung mencoba menyetir motor pakai **`W A S D`** di map 3D buatanmu meskipun belum memilih rute dari 2D.
- **Cek Minimap:** Minimap di pojok kiri atas otomatis menyesuaikan batas area dari posisi 8 `Marker3D` milikmu, sehingga seluruh bangunan, jalan, garis rute statis, dan arah motor tetap tampil proporsional.
