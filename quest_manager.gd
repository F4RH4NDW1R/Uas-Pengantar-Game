extends Node

const SAVE_PATH := "user://save_jejak_smp.cfg"

# Pengaturan Global
var karakter_cewek: bool = false
var musik_aktif: bool = true
var sfx_aktif: bool = true
var resolusi_list: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900)]
var resolusi_idx: int = 0

# Progres Level 1..5
var level_terbuka: int = 1
var bintang_level: Array[int] = [0, 0, 0, 0, 0]
var skor_terbaik: int = 0
var level_aktif: int = 1

# Status Save Aktif
var has_active_save: bool = false

# Status Misi Harian & Nilai Karakter
var skor: int = 0
var poin_disiplin: int = 100
var hati: int = 3
var max_hati: int = 3
var sisa_waktu: float = 120.0
var batas_waktu_level: float = 120.0

var sampah_dibersihkan: int = 0
var target_sampah: int = 4
var kuis_guru_selesai: bool = false
var anti_bullying_selesai: bool = false
var literasi_digital_selesai: bool = false
var atribut_rapi: bool = false
var waktu_bermain: float = 0.0

const NAMA_HARI: Array[String] = [
	"Hari 1: Orientasi Siswa Baru",
	"Hari 2: Piket & Kebersihan Lingkungan",
	"Hari 3: Kuis Akademik & Literasi Digital",
	"Hari 4: Sahabat Anti-Perundungan",
	"Hari 5: Evaluasi Disiplin & Ujian Sekolah"
]

const NAMA_AREA: Array[String] = [
	"Ruang Kelas 7A & Koridor Utama",
	"Taman & Kebun Ekologi Sekolah",
	"Perpustakaan & Lab Komputer SMP",
	"Kantin Sehat & Plaza Siswa",
	"Aula Serbaguna & Lapangan Utama"
]

const WAKTU_PER_LEVEL: Array[float] = [120.0, 110.0, 100.0, 95.0, 90.0]


func _ready() -> void:
	muat_game()


func reset_misi_harian(lvl: int) -> void:
	level_aktif = clampi(lvl, 1, 5)
	skor = 0
	poin_disiplin = 100
	hati = max_hati
	batas_waktu_level = WAKTU_PER_LEVEL[level_aktif - 1]
	sisa_waktu = batas_waktu_level
	sampah_dibersihkan = 0
	target_sampah = 3 + level_aktif
	kuis_guru_selesai = false
	anti_bullying_selesai = false
	literasi_digital_selesai = false
	atribut_rapi = false
	waktu_bermain = 0.0
	has_active_save = true
	simpan_game()


func semua_misi_selesai() -> bool:
	return (
		sampah_dibersihkan >= target_sampah
		and kuis_guru_selesai
		and anti_bullying_selesai
		and literasi_digital_selesai
	)


func hitung_persen_misi() -> int:
	var done: int = 0
	if sampah_dibersihkan >= target_sampah:
		done += 1
	if kuis_guru_selesai:
		done += 1
	if anti_bullying_selesai:
		done += 1
	if literasi_digital_selesai:
		done += 1
	return done * 25


func simpan_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "karakter_cewek", karakter_cewek)
	cfg.set_value("settings", "musik_aktif", musik_aktif)
	cfg.set_value("settings", "sfx_aktif", sfx_aktif)

	cfg.set_value("progress", "level_terbuka", level_terbuka)
	cfg.set_value("progress", "bintang_level", bintang_level)
	cfg.set_value("progress", "skor_terbaik", skor_terbaik)
	cfg.set_value("progress", "has_active_save", has_active_save)

	cfg.set_value("session", "level_aktif", level_aktif)
	cfg.set_value("session", "skor", skor)
	cfg.set_value("session", "poin_disiplin", poin_disiplin)
	cfg.set_value("session", "hati", hati)
	cfg.set_value("session", "sisa_waktu", sisa_waktu)
	cfg.set_value("session", "batas_waktu_level", batas_waktu_level)
	cfg.set_value("session", "sampah_dibersihkan", sampah_dibersihkan)
	cfg.set_value("session", "target_sampah", target_sampah)
	cfg.set_value("session", "kuis_guru_selesai", kuis_guru_selesai)
	cfg.set_value("session", "anti_bullying_selesai", anti_bullying_selesai)
	cfg.set_value("session", "literasi_digital_selesai", literasi_digital_selesai)
	cfg.save(SAVE_PATH)


func muat_game() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	karakter_cewek = bool(cfg.get_value("settings", "karakter_cewek", false))
	musik_aktif = bool(cfg.get_value("settings", "musik_aktif", true))
	sfx_aktif = bool(cfg.get_value("settings", "sfx_aktif", true))

	level_terbuka = int(cfg.get_value("progress", "level_terbuka", 1))
	var saved_stars = cfg.get_value("progress", "bintang_level", [0, 0, 0, 0, 0])
	if saved_stars is Array and saved_stars.size() == 5:
		for i in range(5):
			bintang_level[i] = int(saved_stars[i])
	skor_terbaik = int(cfg.get_value("progress", "skor_terbaik", 0))
	has_active_save = bool(cfg.get_value("progress", "has_active_save", false))

	level_aktif = int(cfg.get_value("session", "level_aktif", 1))
	skor = int(cfg.get_value("session", "skor", 0))
	poin_disiplin = int(cfg.get_value("session", "poin_disiplin", 100))
	hati = int(cfg.get_value("session", "hati", max_hati))
	batas_waktu_level = float(cfg.get_value("session", "batas_waktu_level", 120.0))
	sisa_waktu = float(cfg.get_value("session", "sisa_waktu", batas_waktu_level))
	sampah_dibersihkan = int(cfg.get_value("session", "sampah_dibersihkan", 0))
	target_sampah = int(cfg.get_value("session", "target_sampah", 3 + level_aktif))
	kuis_guru_selesai = bool(cfg.get_value("session", "kuis_guru_selesai", false))
	anti_bullying_selesai = bool(cfg.get_value("session", "anti_bullying_selesai", false))
	literasi_digital_selesai = bool(cfg.get_value("session", "literasi_digital_selesai", false))
