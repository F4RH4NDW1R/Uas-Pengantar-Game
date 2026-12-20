extends Node2D

enum Screen {
	MAIN_MENU,
	LEVEL_SELECT,
	SETTINGS,
	GAMEPLAY,
	DIALOGUE,
	PAUSED,
	GAME_OVER,
	LEVEL_COMPLETE
}

var current_screen: int = Screen.MAIN_MENU
var game_over_alasan: String = ""

# Node Gameplay Utama
var world_root: Node2D
var bg_sprite: Sprite2D
var player_body: CharacterBody2D
var player_sprite: Sprite2D
var interact_areas: Array = []
var objek_terdekat: Dictionary = {}

# State Dialog
var dlg_pembicara: String = ""
var dlg_teks: String = ""
var dlg_opsi: Array = []
var dlg_benar: int = 0
var dlg_tipe: String = ""
var dlg_umpan_balik: String = ""

# Tekstur
var tex_menu_bg: Texture2D
var tex_levels: Array[Texture2D] = []
var tex_desk: Texture2D
var tex_trash: Texture2D
var tex_pc: Texture2D
var tex_boy: Texture2D
var tex_girl: Texture2D
var tex_guru: Texture2D
var tex_teman: Texture2D
var tex_bully: Texture2D
var tex_osis: Texture2D

var ui_layer: CanvasLayer
var ui_root: Control
var hud_hati_lbl: Label
var hud_waktu_lbl: Label
var hud_skor_lbl: Label
var hud_misi_lbl: Label
var btn_aksi: Button

var dpad_dir := Vector2.ZERO
var save_tick: float = 0.0

const BANK_KUIS_GURU := [
	{
		"guru": "Bu Sari (Guru IPA)",
		"tanya": "Sampah plastik dan botol kemasan sebaiknya dipisahkan ke tempat sampah jenis apa agar bisa didaur ulang?",
		"opsi": ["Sampah Organik", "Sampah Anorganik", "Sampah B3 Kimia"],
		"benar": 1
	},
	{
		"guru": "Pak Budi (Guru Matematika)",
		"tanya": "Jika 3x - 4 = 14, berapakah nilai x yang memenuhi persamaan tersebut?",
		"opsi": ["x = 6", "x = 5", "x = 4"],
		"benar": 0
	},
	{
		"guru": "Bu Rina (Guru Bahasa Indonesia)",
		"tanya": "Kalimat yang berisi gagasan utama dalam sebuah paragraf disebut...",
		"opsi": ["Kalimat Penjelas", "Kalimat Utama", "Kalimat Penghubung"],
		"benar": 1
	},
	{
		"guru": "Pak Dimas (Guru IPS)",
		"tanya": "Kegiatan saling menghargai perbedaan suku dan budaya antar teman di sekolah mencerminkan nilai...",
		"opsi": ["Individualisme", "Toleransi & Kebhinekaan", "Persaingan Bebas"],
		"benar": 1
	},
	{
		"guru": "Bu Lilis (Guru PPKn)",
		"tanya": "Menaati tata tertib sekolah dan datang tepat waktu merupakan wujud sikap...",
		"opsi": ["Disiplin & Tanggung Jawab", "Acuh Tak Acuh", "Mencari Perhatian"],
		"benar": 0
	}
]

const BANK_LITERASI_DIGITAL := [
	{
		"tanya": "Kamu menerima pesan berantai di grup kelas tanpa sumber resmi. Apa tindakan literasi digital yang tepat?",
		"opsi": [
			"Langsung meneruskan ke semua grup agar cepat viral",
			"Cek kebenaran ke pengumuman resmi sekolah / wali kelas",
			"Menambahkan komentar panik di media sosial"
		],
		"benar": 1
	},
	{
		"tanya": "Temanmu meminta kata sandi (password) akun belajar online milikmu. Sikap yang benar adalah...",
		"opsi": [
			"Memberikannya karena dia teman akrab",
			"Menolak sopan karena password bersifat rahasia pribadi",
			"Menulis password di papan tulis kelas"
		],
		"benar": 1
	}
]


func _muat_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			return res
	var abs_p := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _ready() -> void:
	tex_menu_bg = _muat_tex("res://bg_menu.jpg")
	for i in range(1, 6):
		tex_levels.append(_muat_tex("res://bg_level%d.png" % i))
	tex_desk = _muat_tex("res://desk.png")
	tex_trash = _muat_tex("res://trash.png")
	tex_pc = _muat_tex("res://pc_kiosk.png")
	tex_boy = _muat_tex("res://player_boy.png")
	tex_girl = _muat_tex("res://player_girl.png")
	tex_guru = _muat_tex("res://npc_guru.png")
	tex_teman = _muat_tex("res://npc_teman.png")
	tex_bully = _muat_tex("res://npc_bully.png")
	tex_osis = _muat_tex("res://npc_osis.png")

	world_root = Node2D.new()
	world_root.visible = false
	add_child(world_root)

	ui_layer = CanvasLayer.new()
	add_child(ui_layer)
	ui_root = Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(ui_root)

	_bangun_ui()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		QuestManager.simpan_game()
		get_tree().quit()


func _process(delta: float) -> void:
	if current_screen == Screen.GAMEPLAY:
		QuestManager.waktu_bermain += delta
		QuestManager.sisa_waktu = maxf(0.0, QuestManager.sisa_waktu - delta)
		save_tick += delta
		if save_tick >= 5.0:
			save_tick = 0.0
			QuestManager.simpan_game()

		if QuestManager.sisa_waktu <= 0.0:
			game_over_alasan = "Waktu Habis! Kamu belum menyelesaikan semua misi tepat waktu."
			current_screen = Screen.GAME_OVER
			QuestManager.has_active_save = false
			QuestManager.simpan_game()
			_bangun_ui()
			return

		_gerak_player(delta)
		_cek_objek_terdekat()
		_perbarui_hud()


func _gerak_player(_delta: float) -> void:
	if player_body == null:
		return
	var dir := dpad_dir
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y += 1.0
	if dir.length() > 1.0:
		dir = dir.normalized()
	player_body.velocity = dir * 240.0
	player_body.move_and_slide()
	player_body.position.x = clampf(player_body.position.x, 70.0, 1210.0)
	player_body.position.y = clampf(player_body.position.y, 445.0, 650.0)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if current_screen == Screen.GAMEPLAY:
			if event.keycode == KEY_E or event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
				_lakukan_aksi()
			elif event.keycode == KEY_ESCAPE:
				current_screen = Screen.PAUSED
				QuestManager.simpan_game()
				_bangun_ui()


func _cek_objek_terdekat() -> void:
	objek_terdekat = {}
	if player_body == null:
		return
	var min_dist: float = 115.0
	for item in interact_areas:
		var node: Node2D = item["node"]
		if not is_instance_valid(node) or not node.visible:
			continue
		var d: float = player_body.position.distance_to(node.position)
		if d < min_dist:
			min_dist = d
			objek_terdekat = item
	if btn_aksi != null:
		if objek_terdekat.is_empty():
			btn_aksi.text = "Aksi (E)"
			btn_aksi.disabled = true
		else:
			btn_aksi.text = "Aksi: %s (E)" % objek_terdekat["label"]
			btn_aksi.disabled = false


func _lakukan_aksi() -> void:
	if objek_terdekat.is_empty():
		return
	var tipe: String = objek_terdekat["tipe"]
	if tipe == "sampah":
		objek_terdekat["node"].visible = false
		QuestManager.sampah_dibersihkan += 1
		QuestManager.skor += 25
		QuestManager.simpan_game()
		_cek_selesai_level()
	elif tipe == "guru":
		if QuestManager.kuis_guru_selesai:
			_buka_info("Guru", "Kuis akademik hari ini sudah selesai! Kerja bagus.")
		else:
			var q: Dictionary = BANK_KUIS_GURU[(QuestManager.level_aktif - 1) % BANK_KUIS_GURU.size()]
			_buka_kuis(q["guru"], q["tanya"], q["opsi"], q["benar"], "guru")
	elif tipe == "pc":
		if QuestManager.literasi_digital_selesai:
			_buka_info("Komputer Lab", "Misi literasi digital sudah selesai!")
		else:
			var q: Dictionary = BANK_LITERASI_DIGITAL[(QuestManager.level_aktif - 1) % BANK_LITERASI_DIGITAL.size()]
			_buka_kuis("Lab Literasi Digital", q["tanya"], q["opsi"], q["benar"], "pc")
	elif tipe == "bully":
		if QuestManager.anti_bullying_selesai:
			_buka_info("Sahabat Anti-Bullying", "Terima kasih sudah membantu menyelesaikan konflik dengan damai!")
		else:
			_buka_kuis(
				"Situasi Perundungan",
				"Seorang siswa diejek teman sekelasnya. Sikap terbaik yang harus kamu lakukan adalah...",
				[
					"Ikut menertawakan agar terlihat kompak",
					"Melerai dengan tenang, membela korban, dan melapor ke guru BK",
					"Membalas dengan memukul pelaku"
				],
				1,
				"bully"
			)


func _buka_kuis(pembicara: String, tanya: String, opsi: Array, benar: int, tipe: String) -> void:
	dlg_pembicara = pembicara
	dlg_teks = tanya
	dlg_opsi = opsi
	dlg_benar = benar
	dlg_tipe = tipe
	dlg_umpan_balik = ""
	current_screen = Screen.DIALOGUE
	_bangun_ui()


func _buka_info(pembicara: String, teks: String) -> void:
	dlg_pembicara = pembicara
	dlg_teks = teks
	dlg_opsi = []
	dlg_tipe = "info"
	dlg_umpan_balik = ""
	current_screen = Screen.DIALOGUE
	_bangun_ui()


func _jawab_kuis(idx: int) -> void:
	if idx == dlg_benar:
		QuestManager.skor += 100
		QuestManager.poin_disiplin = mini(100, QuestManager.poin_disiplin + 5)
		if dlg_tipe == "guru":
			QuestManager.kuis_guru_selesai = true
		elif dlg_tipe == "pc":
			QuestManager.literasi_digital_selesai = true
		elif dlg_tipe == "bully":
			QuestManager.anti_bullying_selesai = true
		QuestManager.simpan_game()
		current_screen = Screen.GAMEPLAY
		_bangun_ui()
		_cek_selesai_level()
	else:
		QuestManager.hati = maxi(0, QuestManager.hati - 1)
		QuestManager.poin_disiplin = maxi(0, QuestManager.poin_disiplin - 10)
		QuestManager.simpan_game()
		if QuestManager.hati <= 0:
			game_over_alasan = "Nyawa Hati Habis! Kamu salah menjawab 3 kali."
			current_screen = Screen.GAME_OVER
			QuestManager.has_active_save = false
			QuestManager.simpan_game()
			_bangun_ui()
		else:
			dlg_umpan_balik = "Jawaban kurang tepat! -1 Hati (Sisa: %d/3). Coba lagi ya!" % QuestManager.hati
			_bangun_ui()


func _cek_selesai_level() -> void:
	if QuestManager.semua_misi_selesai():
		var bintang: int = 1
		if QuestManager.hati >= 3:
			bintang = 3
		elif QuestManager.hati == 2:
			bintang = 2
		var i: int = QuestManager.level_aktif - 1
		QuestManager.bintang_level[i] = maxi(QuestManager.bintang_level[i], bintang)
		if QuestManager.level_aktif < 5 and QuestManager.level_terbuka <= QuestManager.level_aktif:
			QuestManager.level_terbuka = QuestManager.level_aktif + 1
		if QuestManager.skor > QuestManager.skor_terbaik:
			QuestManager.skor_terbaik = QuestManager.skor
		QuestManager.has_active_save = false
		QuestManager.simpan_game()
		current_screen = Screen.LEVEL_COMPLETE
		_bangun_ui()


func _bangun_dunia(lvl: int) -> void:
	for c in world_root.get_children():
		c.queue_free()
	interact_areas.clear()

	# Background HD sesuai Level 1..5
	bg_sprite = Sprite2D.new()
	var bg_tex: Texture2D = tex_levels[clampi(lvl - 1, 0, tex_levels.size() - 1)]
	bg_sprite.texture = bg_tex
	bg_sprite.centered = false
	if bg_tex != null:
		bg_sprite.scale = Vector2(1280.0 / bg_tex.get_width(), 720.0 / bg_tex.get_height())
	world_root.add_child(bg_sprite)

	# Props: Meja Guru & Siswa
	for dp in [Vector2(210, 480), Vector2(360, 480), Vector2(920, 480)]:
		var desk := Sprite2D.new()
		desk.texture = tex_desk
		desk.position = dp
		desk.scale = Vector2(0.45, 0.45)
		world_root.add_child(desk)

	# Komputer Kiosk (Misi Literasi Digital)
	var pc := Sprite2D.new()
	pc.texture = tex_pc
	pc.position = Vector2(1070, 485)
	pc.scale = Vector2(0.45, 0.45)
	world_root.add_child(pc)
	interact_areas.append({"node": pc, "tipe": "pc", "label": "Komputer"})

	# NPC Guru
	var guru := Sprite2D.new()
	guru.texture = tex_guru
	guru.position = Vector2(280, 455)
	guru.scale = Vector2(0.44, 0.44)
	world_root.add_child(guru)
	interact_areas.append({"node": guru, "tipe": "guru", "label": "Kuis Guru"})

	# NPC Bully (Misi Anti-Bullying)
	var bully := Sprite2D.new()
	bully.texture = tex_bully
	bully.position = Vector2(740, 520)
	bully.scale = Vector2(0.42, 0.42)
	world_root.add_child(bully)
	interact_areas.append({"node": bully, "tipe": "bully", "label": "Anti-Bullying"})

	# NPC Teman & OSIS (dekoratif)
	var teman := Sprite2D.new()
	teman.texture = tex_teman
	teman.position = Vector2(660, 525)
	teman.scale = Vector2(0.40, 0.40)
	world_root.add_child(teman)

	var osis := Sprite2D.new()
	osis.texture = tex_osis
	osis.position = Vector2(490, 465)
	osis.scale = Vector2(0.40, 0.40)
	world_root.add_child(osis)

	# Tempat sampah misi
	var trash_positions := [
		Vector2(140, 610), Vector2(440, 600), Vector2(620, 625),
		Vector2(860, 605), Vector2(1140, 610), Vector2(310, 625),
		Vector2(980, 620), Vector2(540, 610)
	]
	for i in range(QuestManager.target_sampah):
		if i < trash_positions.size():
			var tr := Sprite2D.new()
			tr.texture = tex_trash
			tr.position = trash_positions[i]
			tr.scale = Vector2(0.32, 0.32)
			if i < QuestManager.sampah_dibersihkan:
				tr.visible = false
			world_root.add_child(tr)
			interact_areas.append({"node": tr, "tipe": "sampah", "label": "Ambil Sampah"})

	# Player
	player_body = CharacterBody2D.new()
	player_body.position = Vector2(540, 560)
	player_sprite = Sprite2D.new()
	player_sprite.texture = tex_girl if QuestManager.karakter_cewek else tex_boy
	player_sprite.scale = Vector2(0.44, 0.44)
	player_body.add_child(player_sprite)
	world_root.add_child(player_body)


func _mulai_level(lvl: int, baru: bool = true) -> void:
	if baru:
		QuestManager.reset_misi_harian(lvl)
	_bangun_dunia(QuestManager.level_aktif)
	world_root.visible = true
	current_screen = Screen.GAMEPLAY
	_bangun_ui()


func _perbarui_hud() -> void:
	if hud_hati_lbl != null:
		var hs: String = ""
		for i in range(QuestManager.max_hati):
			hs += "♥ " if i < QuestManager.hati else "♡ "
		hud_hati_lbl.text = hs.strip_edges()
	if hud_waktu_lbl != null:
		var m: int = int(QuestManager.sisa_waktu) / 60
		var s: int = int(QuestManager.sisa_waktu) % 60
		hud_waktu_lbl.text = "⏱ %02d:%02d" % [m, s]
		hud_waktu_lbl.modulate = Color(1.0, 0.35, 0.35) if QuestManager.sisa_waktu < 20.0 else Color(1, 1, 1)
	if hud_skor_lbl != null:
		hud_skor_lbl.text = "Skor: %d | Lv.%d" % [QuestManager.skor, QuestManager.level_aktif]
	if hud_misi_lbl != null:
		hud_misi_lbl.text = "Sampah %d/%d | Guru: %s | PC: %s | Anti-Bully: %s" % [
			QuestManager.sampah_dibersihkan, QuestManager.target_sampah,
			"OK" if QuestManager.kuis_guru_selesai else "-",
			"OK" if QuestManager.literasi_digital_selesai else "-",
			"OK" if QuestManager.anti_bullying_selesai else "-"
		]


func _buat_panel(pos: Vector2, sz: Vector2, col := Color(0.08, 0.12, 0.20, 0.88)) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.corner_radius_top_left = 18
	sb.corner_radius_top_right = 18
	sb.corner_radius_bottom_left = 18
	sb.corner_radius_bottom_right = 18
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = Color(0.45, 0.72, 0.98, 0.65)
	p.add_theme_stylebox_override("panel", sb)
	return p


func _buat_tombol(teks: String, pos: Vector2, sz: Vector2, bg := Color(0.18, 0.48, 0.86)) -> Button:
	var b := Button.new()
	b.text = teks
	b.position = pos
	b.size = sz
	b.add_theme_font_size_override("font_size", 20)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = 12
	sb.corner_radius_top_right = 12
	sb.corner_radius_bottom_left = 12
	sb.corner_radius_bottom_right = 12
	b.add_theme_stylebox_override("normal", sb)
	return b


func _bangun_ui() -> void:
	for c in ui_root.get_children():
		c.queue_free()
	hud_hati_lbl = null
	hud_waktu_lbl = null
	hud_skor_lbl = null
	hud_misi_lbl = null
	btn_aksi = null

	if current_screen == Screen.MAIN_MENU:
		world_root.visible = false
		var bg := TextureRect.new()
		bg.texture = tex_menu_bg
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ui_root.add_child(bg)

		var panel := _buat_panel(Vector2(340, 110), Vector2(600, 500))
		ui_root.add_child(panel)

		var title := Label.new()
		title.text = "JEJAK SISWA SMP"
		title.position = Vector2(0, 36)
		title.size = Vector2(600, 56)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 42)
		title.modulate = Color(1.0, 0.92, 0.55)
		panel.add_child(title)

		var sub := Label.new()
		sub.text = "Edisi HD • 5 Level Sekolah • 3 Hati • Auto-Save"
		sub.position = Vector2(0, 92)
		sub.size = Vector2(600, 30)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_font_size_override("font_size", 18)
		panel.add_child(sub)

		var y: float = 148.0
		if QuestManager.has_active_save:
			var btn_cont := _buat_tombol("▶  LANJUTKAN MAIN (Lv.%d)" % QuestManager.level_aktif, Vector2(110, y), Vector2(380, 54), Color(0.14, 0.64, 0.36))
			btn_cont.pressed.connect(func(): _mulai_level(QuestManager.level_aktif, false))
			panel.add_child(btn_cont)
			y += 68.0

		var btn_play := _buat_tombol("★  MULAI BARU", Vector2(110, y), Vector2(380, 52), Color(0.18, 0.48, 0.86))
		btn_play.pressed.connect(func(): _mulai_level(1, true))
		panel.add_child(btn_play)
		y += 66.0

		var btn_lvl := _buat_tombol("PILIH LEVEL (1 - 5)", Vector2(110, y), Vector2(380, 50), Color(0.28, 0.38, 0.56))
		btn_lvl.pressed.connect(func(): current_screen = Screen.LEVEL_SELECT; _bangun_ui())
		panel.add_child(btn_lvl)
		y += 64.0

		var btn_set := _buat_tombol("PENGATURAN KARAKTER", Vector2(110, y), Vector2(380, 50), Color(0.32, 0.34, 0.46))
		btn_set.pressed.connect(func(): current_screen = Screen.SETTINGS; _bangun_ui())
		panel.add_child(btn_set)
		y += 64.0

		var btn_exit := _buat_tombol("KELUAR", Vector2(110, y), Vector2(380, 48), Color(0.68, 0.22, 0.24))
		btn_exit.pressed.connect(func(): QuestManager.simpan_game(); get_tree().quit())
		panel.add_child(btn_exit)

	elif current_screen == Screen.LEVEL_SELECT:
		world_root.visible = false
		var bg := TextureRect.new()
		bg.texture = tex_menu_bg
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ui_root.add_child(bg)

		var panel := _buat_panel(Vector2(220, 70), Vector2(840, 580))
		ui_root.add_child(panel)

		var t := Label.new()
		t.text = "PILIH LEVEL & AREA SEKOLAH (HARI 1 - 5)"
		t.position = Vector2(0, 24)
		t.size = Vector2(840, 44)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_theme_font_size_override("font_size", 28)
		panel.add_child(t)

		for i in range(5):
			var lvl: int = i + 1
			var terkunci: bool = lvl > QuestManager.level_terbuka
			var b := _buat_tombol(
				"Hari %d: %s  (%s)" % [lvl, QuestManager.NAMA_AREA[i], "🔒" if terkunci else "★".repeat(QuestManager.bintang_level[i])],
				Vector2(60, 88 + i * 78),
				Vector2(720, 62),
				Color(0.26, 0.28, 0.34) if terkunci else Color(0.16, 0.46, 0.78)
			)
			b.disabled = terkunci
			b.pressed.connect(func(): _mulai_level(lvl, true))
			panel.add_child(b)

		var back := _buat_tombol("KEMBALI KE MENU", Vector2(270, 495), Vector2(300, 52), Color(0.45, 0.28, 0.28))
		back.pressed.connect(func(): current_screen = Screen.MAIN_MENU; _bangun_ui())
		panel.add_child(back)

	elif current_screen == Screen.SETTINGS:
		world_root.visible = false
		var bg := TextureRect.new()
		bg.texture = tex_menu_bg
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ui_root.add_child(bg)

		var panel := _buat_panel(Vector2(340, 150), Vector2(600, 420))
		ui_root.add_child(panel)

		var t := Label.new()
		t.text = "PENGATURAN KARAKTER"
		t.position = Vector2(0, 30)
		t.size = Vector2(600, 44)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_theme_font_size_override("font_size", 28)
		panel.add_child(t)

		var btn_boy := _buat_tombol("Siswa Laki-Laki", Vector2(90, 120), Vector2(190, 60), Color(0.16, 0.56, 0.88) if not QuestManager.karakter_cewek else Color(0.3, 0.3, 0.35))
		btn_boy.pressed.connect(func(): QuestManager.karakter_cewek = false; QuestManager.simpan_game(); _bangun_ui())
		panel.add_child(btn_boy)

		var btn_girl := _buat_tombol("Siswi Perempuan", Vector2(320, 120), Vector2(190, 60), Color(0.84, 0.36, 0.58) if QuestManager.karakter_cewek else Color(0.3, 0.3, 0.35))
		btn_girl.pressed.connect(func(): QuestManager.karakter_cewek = true; QuestManager.simpan_game(); _bangun_ui())
		panel.add_child(btn_girl)

		var back := _buat_tombol("SIMPAN & KEMBALI", Vector2(150, 300), Vector2(300, 56), Color(0.16, 0.62, 0.38))
		back.pressed.connect(func(): QuestManager.simpan_game(); current_screen = Screen.MAIN_MENU; _bangun_ui())
		panel.add_child(back)

	elif current_screen == Screen.GAMEPLAY:
		var bar := _buat_panel(Vector2(16, 12), Vector2(1248, 66), Color(0.06, 0.10, 0.18, 0.86))
		ui_root.add_child(bar)

		hud_hati_lbl = Label.new()
		hud_hati_lbl.position = Vector2(20, 14)
		hud_hati_lbl.size = Vector2(160, 40)
		hud_hati_lbl.add_theme_font_size_override("font_size", 28)
		hud_hati_lbl.modulate = Color(1.0, 0.32, 0.38)
		bar.add_child(hud_hati_lbl)

		hud_waktu_lbl = Label.new()
		hud_waktu_lbl.position = Vector2(170, 18)
		hud_waktu_lbl.size = Vector2(160, 36)
		hud_waktu_lbl.add_theme_font_size_override("font_size", 24)
		bar.add_child(hud_waktu_lbl)

		hud_skor_lbl = Label.new()
		hud_skor_lbl.position = Vector2(320, 18)
		hud_skor_lbl.size = Vector2(220, 36)
		hud_skor_lbl.add_theme_font_size_override("font_size", 22)
		bar.add_child(hud_skor_lbl)

		hud_misi_lbl = Label.new()
		hud_misi_lbl.position = Vector2(520, 20)
		hud_misi_lbl.size = Vector2(560, 34)
		hud_misi_lbl.add_theme_font_size_override("font_size", 18)
		bar.add_child(hud_misi_lbl)

		var btn_pause := _buat_tombol("PAUSE", Vector2(1110, 12), Vector2(118, 42), Color(0.42, 0.34, 0.22))
		btn_pause.pressed.connect(func(): current_screen = Screen.PAUSED; QuestManager.simpan_game(); _bangun_ui())
		bar.add_child(btn_pause)

		btn_aksi = _buat_tombol("Aksi (E)", Vector2(1010, 640), Vector2(246, 56), Color(0.14, 0.62, 0.38))
		btn_aksi.pressed.connect(_lakukan_aksi)
		ui_root.add_child(btn_aksi)

		_perbarui_hud()

	elif current_screen == Screen.DIALOGUE:
		var panel := _buat_panel(Vector2(210, 160), Vector2(860, 420))
		ui_root.add_child(panel)

		var spk := Label.new()
		spk.text = dlg_pembicara
		spk.position = Vector2(36, 24)
		spk.size = Vector2(788, 36)
		spk.add_theme_font_size_override("font_size", 26)
		spk.modulate = Color(1.0, 0.90, 0.45)
		panel.add_child(spk)

		var txt := Label.new()
		txt.text = dlg_teks
		txt.position = Vector2(36, 72)
		txt.size = Vector2(788, 96)
		txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		txt.add_theme_font_size_override("font_size", 20)
		panel.add_child(txt)

		if dlg_umpan_balik != "":
			var fb := Label.new()
			fb.text = dlg_umpan_balik
			fb.position = Vector2(36, 152)
			fb.size = Vector2(788, 30)
			fb.modulate = Color(1.0, 0.42, 0.42)
			fb.add_theme_font_size_override("font_size", 18)
			panel.add_child(fb)

		if dlg_opsi.is_empty():
			var ok_b := _buat_tombol("TUTUP", Vector2(310, 320), Vector2(240, 52), Color(0.18, 0.48, 0.86))
			ok_b.pressed.connect(func(): current_screen = Screen.GAMEPLAY; _bangun_ui())
			panel.add_child(ok_b)
		else:
			for i in range(dlg_opsi.size()):
				var b := _buat_tombol("%d. %s" % [i + 1, dlg_opsi[i]], Vector2(36, 195 + i * 64), Vector2(788, 54), Color(0.16, 0.40, 0.68))
				b.pressed.connect(func(): _jawab_kuis(i))
				panel.add_child(b)

	elif current_screen == Screen.PAUSED:
		var panel := _buat_panel(Vector2(420, 190), Vector2(440, 330))
		ui_root.add_child(panel)

		var t := Label.new()
		t.text = "GAME DIJEDA"
		t.position = Vector2(0, 28)
		t.size = Vector2(440, 44)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_theme_font_size_override("font_size", 32)
		panel.add_child(t)

		var b1 := _buat_tombol("LANJUTKAN", Vector2(70, 96), Vector2(300, 54), Color(0.14, 0.64, 0.36))
		b1.pressed.connect(func(): current_screen = Screen.GAMEPLAY; _bangun_ui())
		panel.add_child(b1)

		var b2 := _buat_tombol("SIMPAN & KE MENU", Vector2(70, 168), Vector2(300, 54), Color(0.18, 0.48, 0.86))
		b2.pressed.connect(func(): QuestManager.simpan_game(); current_screen = Screen.MAIN_MENU; _bangun_ui())
		panel.add_child(b2)

		var b3 := _buat_tombol("ULANGI LEVEL", Vector2(70, 240), Vector2(300, 54), Color(0.68, 0.24, 0.24))
		b3.pressed.connect(func(): _mulai_level(QuestManager.level_aktif, true))
		panel.add_child(b3)

	elif current_screen == Screen.GAME_OVER:
		var panel := _buat_panel(Vector2(360, 190), Vector2(560, 320))
		ui_root.add_child(panel)

		var t := Label.new()
		t.text = "GAME OVER"
		t.position = Vector2(0, 30)
		t.size = Vector2(560, 48)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_theme_font_size_override("font_size", 38)
		t.modulate = Color(1.0, 0.35, 0.35)
		panel.add_child(t)

		var sub := Label.new()
		sub.text = game_over_alasan
		sub.position = Vector2(40, 95)
		sub.size = Vector2(480, 56)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.add_theme_font_size_override("font_size", 20)
		panel.add_child(sub)

		var b1 := _buat_tombol("COBA LAGI", Vector2(130, 170), Vector2(300, 54), Color(0.18, 0.48, 0.86))
		b1.pressed.connect(func(): _mulai_level(QuestManager.level_aktif, true))
		panel.add_child(b1)

		var b2 := _buat_tombol("MENU UTAMA", Vector2(130, 240), Vector2(300, 50), Color(0.38, 0.38, 0.45))
		b2.pressed.connect(func(): current_screen = Screen.MAIN_MENU; _bangun_ui())
		panel.add_child(b2)

	elif current_screen == Screen.LEVEL_COMPLETE:
		var panel := _buat_panel(Vector2(360, 170), Vector2(560, 360))
		ui_root.add_child(panel)

		var t := Label.new()
		t.text = "LEVEL %d SELESAI! 🎉" % QuestManager.level_aktif
		t.position = Vector2(0, 28)
		t.size = Vector2(560, 48)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_theme_font_size_override("font_size", 34)
		t.modulate = Color(0.45, 1.0, 0.58)
		panel.add_child(t)

		var info := Label.new()
		info.text = "Skor: %d  |  Sisa Hati: %d/3" % [QuestManager.skor, QuestManager.hati]
		info.position = Vector2(0, 92)
		info.size = Vector2(560, 40)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info.add_theme_font_size_override("font_size", 24)
		panel.add_child(info)

		if QuestManager.level_aktif < 5:
			var bn := _buat_tombol("LEVEL BERIKUTNYA", Vector2(130, 168), Vector2(300, 54), Color(0.14, 0.64, 0.36))
			bn.pressed.connect(func(): _mulai_level(QuestManager.level_aktif + 1, true))
			panel.add_child(bn)

		var bm := _buat_tombol("MENU UTAMA", Vector2(130, 240), Vector2(300, 52), Color(0.18, 0.48, 0.86))
		bm.pressed.connect(func(): current_screen = Screen.MAIN_MENU; _bangun_ui())
		panel.add_child(bm)
