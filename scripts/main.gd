extends Node2D

# SAN LUIS A GOLPES - Prototipo 2.6
# Pantalla ilustrada de seleccion de personajes + presentacion del nivel.

var FONT: Font
var selection_texture: Texture2D
var alex_sprites: Dictionary = {}
var player_moving := [false, false, false]
const NAMES = ["ALEX", "MEMO", "ROBERT"]
const COLORS = [Color("#d93636"), Color("#2767b8"), Color("#bfc4ce")]
const DESCRIPTIONS = ["EQUILIBRADO", "FUERZA Y RESISTENCIA", "VELOCIDAD Y AGILIDAD"]
const SPECIALS = ["GOLPE VERSATIL", "GOLPE DEMOLEDOR", "SUPER VELOCIDAD"]
const STATS = [[3, 3, 3, 3], [5, 2, 5, 2], [2, 5, 3, 2]]
const PLAYER_KEYS = [
    {"left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN, "attack": KEY_SPACE, "jump": KEY_Z, "confirm": KEY_ENTER},
    {"left": KEY_A, "right": KEY_D, "up": KEY_W, "down": KEY_S, "attack": KEY_F, "jump": KEY_R, "confirm": KEY_G},
    {"left": KEY_J, "right": KEY_L, "up": KEY_I, "down": KEY_K, "attack": KEY_H, "jump": KEY_Y, "confirm": KEY_U}
]

# Dimensiones logicas del escenario: 398.222 x 224, proporcion 16:9.
# Todo el dibujo se escala uniformemente al lienzo nativo de 1920 x 1080.
const WORLD_WIDTH := 1600.0
const VIEW_WIDTH := 398.2222222
const LOGICAL_TO_FULL_HD := 4.8214285714
const UI_CENTER_OFFSET := 39.1111111
const TEXT_RENDER_SCALE := 4.8214285714
var _active_draw_offset := Vector2.ZERO
const TOTAL_WAVES := 5
const LEVEL_INTRO_DURATION := 3.2
var level_intro_time := 0.0
var camera_x := 0.0
var camera_locked_for_wave := true
var wave_number := 1

var mode := "players"
var active_players := 1
var selected := [0, 1, 2]
var confirmed := [false, false, false]
var previous_keys := {}
var player_positions := [Vector2(75, 174), Vector2(160, 181), Vector2(245, 174)]
var attack_flash := [0.0, 0.0, 0.0]
var jump_height := [0.0, 0.0, 0.0]
var jump_velocity := [0.0, 0.0, 0.0]
var jump_attack_flash := [0.0, 0.0, 0.0]
var combo_stage := [0, 0, 0]
var combo_timer := [0.0, 0.0, 0.0]
var enemies := [Vector2(220, 178), Vector2(265, 157), Vector2(305, 188)]
var enemy_health := [2, 2, 2]
var enemy_max_health := [2, 2, 2]
var enemy_is_boss := [false, false, false]
# 0: pandillero equilibrado, 1: agil, 2: grandote resistente.
var enemy_types := [0, 1, 2]
var enemy_attack_timers := [0.0, 0.0, 0.0]
# 0: acercamiento/espera, 1: preparacion visible, 2: golpe/recuperacion.
var enemy_attack_states := [0, 0, 0]
var enemy_attack_phase := [0.0, 0.0, 0.0]
var enemy_facing := [-1.0, -1.0, -1.0]
var enemy_attack_count := [0, 0, 0]
# Ciclo del jefe: 0 = un proyectil, 1 = dos proyectiles, 2 = acercamiento y batazo.
var boss_cycle_step := [0, 0, 0]
var boss_projectiles: Array[Dictionary] = []
var player_health := [5, 5, 5]
var player_facing := [1.0, -1.0, 1.0]
var player_invulnerability := [0.0, 0.0, 0.0]
var game_message := ""
var elapsed := 0.0
var message := "ELIGE CUANTOS JUGADORES"

func _ready() -> void:
    FONT = ThemeDB.fallback_font
    _load_alex_sprites()
    selection_texture = load("res://assets/ui/character_select.png") as Texture2D
    scale = Vector2(LOGICAL_TO_FULL_HD, LOGICAL_TO_FULL_HD)
    get_window().title = "SAN LUIS A GOLPES - Prototipo 2.5"

func _load_alex_sprites() -> void:
    # Cada estado carga una secuencia completa de fotogramas independientes.
    var frame_counts := {
        "idle": 4,
        "walk": 6,
        "punch": 4,
        "kick": 5,
        "jump": 4,
        "special": 5,
        "hit": 4,
        "recover": 4
    }
    for state in frame_counts.keys():
        var frames: Array = []
        var left_frames: Array = []
        for frame_index in range(frame_counts[state]):
            var suffix := "%02d" % frame_index
            var right_texture := load("res://assets/alex/%s_%s.png" % [state, suffix]) as Texture2D
            var left_texture := load("res://assets/alex/%s_%s_left.png" % [state, suffix]) as Texture2D
            if right_texture != null:
                frames.append(right_texture)
            if left_texture != null:
                left_frames.append(left_texture)
        alex_sprites[state] = frames
        alex_sprites[state + "_left"] = left_frames

func _process(delta: float) -> void:
    elapsed += delta
    if mode == "players":
        _process_player_count()
    elif mode == "select":
        _process_selection()
    elif mode == "intro":
        _process_level_intro(delta)
    elif mode == "game":
        _process_game(delta)
    queue_redraw()

func _pressed_once(key: int) -> bool:
    var now := Input.is_key_pressed(key)
    var was: bool = previous_keys.get(key, false)
    previous_keys[key] = now
    return now and not was

func _process_player_count() -> void:
    if _pressed_once(KEY_LEFT):
        active_players = maxi(1, active_players - 1)
    if _pressed_once(KEY_RIGHT):
        active_players = mini(3, active_players + 1)
    if _pressed_once(KEY_ENTER) or _pressed_once(KEY_SPACE):
        confirmed = [false, false, false]
        mode = "select"
        message = "ELIGE TU PERSONAJE"

func _process_selection() -> void:
    if _pressed_once(KEY_ESCAPE):
        mode = "players"
        confirmed = [false, false, false]
        return

    for i in range(active_players):
        if confirmed[i]:
            continue
        var keys: Dictionary = PLAYER_KEYS[i]
        if _pressed_once(keys.left):
            selected[i] = (selected[i] + 2) % 3
        if _pressed_once(keys.right):
            selected[i] = (selected[i] + 1) % 3
        if _pressed_once(keys.confirm):
            confirmed[i] = true

    var all_confirmed := true
    for i in range(active_players):
        if not confirmed[i]:
            all_confirmed = false
    if all_confirmed:
        mode = "intro"
        level_intro_time = LEVEL_INTRO_DURATION
        message = "¡A PELEAR!"
        # Reinicia posiciones, enemigos y camara para la primera partida.
        player_positions = [Vector2(75, 174), Vector2(160, 181), Vector2(245, 174)]
        wave_number = 1
        _spawn_wave(true)
        player_health = [5, 5, 5]
        player_facing = [1.0, -1.0, 1.0]
        player_invulnerability = [0.0, 0.0, 0.0]
        jump_height = [0.0, 0.0, 0.0]
        jump_velocity = [0.0, 0.0, 0.0]
        jump_attack_flash = [0.0, 0.0, 0.0]
        combo_stage = [0, 0, 0]
        combo_timer = [0.0, 0.0, 0.0]
        camera_x = 0.0
        game_message = ""

func _process_level_intro(delta: float) -> void:
    # La presentacion dura unos segundos y despues libera el combate.
    level_intro_time = maxf(0.0, level_intro_time - delta)
    if level_intro_time <= 0.0:
        mode = "game"

func _process_game(delta: float) -> void:
    if _pressed_once(KEY_ESCAPE):
        mode = "players"
        confirmed = [false, false, false]
        message = "ELIGE CUANTOS JUGADORES"
        return

    if game_message != "":
        if _pressed_once(KEY_ENTER) or _pressed_once(KEY_SPACE):
            mode = "players"
            confirmed = [false, false, false]
            message = "ELIGE CUANTOS JUGADORES"
        return

    for i in range(active_players):
        player_invulnerability[i] = maxf(0.0, player_invulnerability[i] - delta)
        var keys: Dictionary = PLAYER_KEYS[i]
        var direction := Vector2.ZERO
        if Input.is_key_pressed(keys.left): direction.x -= 1.0
        if Input.is_key_pressed(keys.right): direction.x += 1.0
        if Input.is_key_pressed(keys.up): direction.y -= 1.0
        if Input.is_key_pressed(keys.down): direction.y += 1.0
        player_moving[i] = direction.length() > 0.05
        if direction.length() > 1.0:
            direction = direction.normalized()
        if direction.x != 0.0:
            player_facing[i] = signf(direction.x)
        var character_id: int = selected[i]
        var speed := 78.0
        if character_id == 2:
            speed = 105.0
        elif character_id == 1:
            speed = 66.0
        player_positions[i] += direction * speed * delta
        player_positions[i].x = clampf(player_positions[i].x, 12.0, WORLD_WIDTH - 12.0)
        if camera_locked_for_wave:
            player_positions[i].x = clampf(
                player_positions[i].x,
                camera_x + 12.0,
                camera_x + VIEW_WIDTH - 18.0
            )
        player_positions[i].y = clampf(player_positions[i].y, 151.0, 202.0)

        # Salto: parabola visual sin alterar la profundidad del personaje.
        if _pressed_once(keys.jump) and jump_height[i] <= 0.0:
            jump_velocity[i] = 150.0
        if jump_height[i] > 0.0 or jump_velocity[i] > 0.0:
            jump_height[i] += jump_velocity[i] * delta
            jump_velocity[i] -= 390.0 * delta
            if jump_height[i] <= 0.0:
                jump_height[i] = 0.0
                jump_velocity[i] = 0.0

        attack_flash[i] = maxf(0.0, attack_flash[i] - delta)
        jump_attack_flash[i] = maxf(0.0, jump_attack_flash[i] - delta)
        combo_timer[i] = maxf(0.0, combo_timer[i] - delta)
        if _pressed_once(keys.attack):
            if jump_height[i] > 5.0:
                jump_attack_flash[i] = 0.30
                _hit_nearby_enemies(i, true)
            else:
                if combo_timer[i] <= 0.0:
                    combo_stage[i] = 0
                combo_stage[i] = (combo_stage[i] % 3) + 1
                combo_timer[i] = 0.48
                attack_flash[i] = 0.36
                _hit_nearby_enemies(i, false)

    # IA de enemigos: aproximacion, preparacion, ataque activo y recuperacion.
    for j in range(enemies.size()):
        if enemy_health[j] <= 0:
            continue
        enemy_attack_timers[j] = maxf(0.0, enemy_attack_timers[j] - delta)
        var target_index := 0
        var best_distance := INF
        for i in range(active_players):
            var d: float = enemies[j].distance_to(player_positions[i])
            if d < best_distance:
                best_distance = d
                target_index = i
        var offset: Vector2 = player_positions[target_index] - enemies[j]
        if absf(offset.x) > 0.1:
            enemy_facing[j] = signf(offset.x)

        # Estado 3: el jefe interrumpe los proyectiles y avanza para golpear con el poste.
        if enemy_attack_states[j] == 3:
            var aligned_for_approach := absf(offset.y) <= 14.0
            if absf(offset.x) > 35.0 or not aligned_for_approach:
                var approach := offset.normalized()
                enemies[j] += approach * 48.0 * delta
                enemies[j].x = clampf(enemies[j].x, 8.0, WORLD_WIDTH - 8.0)
                enemies[j].y = clampf(enemies[j].y, 151.0, 202.0)
            else:
                enemy_attack_states[j] = 1
                enemy_attack_phase[j] = 0.58

        elif enemy_attack_states[j] == 1:
            enemy_attack_phase[j] -= delta
            if enemy_attack_phase[j] <= 0.0:
                if enemy_is_boss[j] and boss_cycle_step[j] < 2:
                    # Fase 1: un proyectil. Fase 2: dos proyectiles con ligera dispersion.
                    var base_dir := offset.normalized()
                    if base_dir.length() < 0.1:
                        base_dir = Vector2(-enemy_facing[j], 0.0)
                    var origin: Vector2 = enemies[j] + Vector2(enemy_facing[j] * 17.0, -18.0)
                    if boss_cycle_step[j] == 0:
                        boss_projectiles.append({"pos": origin, "velocity": base_dir * 112.0, "life": 3.0})
                    else:
                        var side_dir := Vector2(-base_dir.y, base_dir.x)
                        boss_projectiles.append({"pos": origin + side_dir * 4.0, "velocity": (base_dir + side_dir * 0.22).normalized() * 105.0, "life": 3.0})
                        boss_projectiles.append({"pos": origin - side_dir * 4.0, "velocity": (base_dir - side_dir * 0.22).normalized() * 105.0, "life": 3.0})
                    boss_cycle_step[j] += 1
                    enemy_attack_states[j] = 2
                    enemy_attack_phase[j] = 0.48
                    enemy_attack_timers[j] = 0.35
                else:
                    # Golpe cuerpo a cuerpo: el jefe usa el poste; los rivales usan puñetazos.
                    var reach := 47.0 if enemy_is_boss[j] else (34.0 if enemy_types[j] == 2 else 31.0)
                    var aligned_for_hit := absf(offset.y) <= 15.0
                    var in_front: bool = offset.x * enemy_facing[j] >= -3.0
                    if absf(offset.x) <= reach and aligned_for_hit and in_front and player_invulnerability[target_index] <= 0.0:
                        var damage := 2 if enemy_is_boss[j] else (2 if enemy_types[j] == 2 else 1)
                        player_health[target_index] = maxi(0, player_health[target_index] - damage)
                        player_invulnerability[target_index] = 0.90
                    enemy_attack_states[j] = 2
                    enemy_attack_phase[j] = 0.42 if enemy_is_boss[j] else 0.30
                    enemy_attack_timers[j] = 0.55 if enemy_is_boss[j] else (0.85 if enemy_types[j] == 1 else 1.05)
                    if enemy_is_boss[j]:
                        boss_cycle_step[j] = 0

        elif enemy_attack_states[j] == 2:
            enemy_attack_phase[j] -= delta
            if enemy_attack_phase[j] <= 0.0:
                enemy_attack_states[j] = 0

        elif enemy_is_boss[j]:
            # El jefe lanza sus dos patrones a distancia; luego entra en modo de persecucion.
            if boss_cycle_step[j] < 2:
                if best_distance > 155.0:
                    var boss_move_dir := offset.normalized()
                    enemies[j] += boss_move_dir * 22.0 * delta
                    enemies[j].x = clampf(enemies[j].x, 8.0, WORLD_WIDTH - 8.0)
                    enemies[j].y = clampf(enemies[j].y, 151.0, 202.0)
                elif enemy_attack_timers[j] <= 0.0:
                    enemy_attack_states[j] = 1
                    enemy_attack_phase[j] = 0.52
            else:
                enemy_attack_states[j] = 3

        else:
            var attack_distance := 34.0 if enemy_types[j] == 2 else 30.0
            if best_distance > attack_distance:
                var enemy_move_dir := offset.normalized()
                var enemy_speed := 34.0
                if enemy_types[j] == 1:
                    enemy_speed = 46.0
                elif enemy_types[j] == 2:
                    enemy_speed = 25.0
                enemies[j] += enemy_move_dir * enemy_speed * delta
                enemies[j].x = clampf(enemies[j].x, 8.0, WORLD_WIDTH - 8.0)
                enemies[j].y = clampf(enemies[j].y, 151.0, 202.0)
            elif enemy_attack_timers[j] <= 0.0:
                enemy_attack_states[j] = 1
                enemy_attack_phase[j] = 0.38 if enemy_types[j] == 1 else (0.58 if enemy_types[j] == 2 else 0.46)

    _process_boss_projectiles(delta)

    # Cuando cae el ultimo enemigo, comienza la siguiente oleada.
    if _all_enemies_defeated():
        if wave_number < TOTAL_WAVES:
            wave_number += 1
            _spawn_wave(false)
        else:
            game_message = "¡VICTORIA! SUPERASTE TODAS LAS OLEADAS"

    # La camara solo avanza cuando no quedan enemigos visibles.
    _update_camera(delta)

    var all_players_down := true
    for i in range(active_players):
        if player_health[i] > 0:
            all_players_down = false
    if all_players_down:
        game_message = "¡TE HAN DERROTADO! INTENTA DE NUEVO"

func _process_boss_projectiles(delta: float) -> void:
    for k in range(boss_projectiles.size() - 1, -1, -1):
        var projectile: Dictionary = boss_projectiles[k]
        var pos: Vector2 = projectile["pos"]
        var velocity: Vector2 = projectile["velocity"]
        var life: float = float(projectile["life"]) - delta
        pos += velocity * delta
        var removed := life <= 0.0
        for i in range(active_players):
            if player_invulnerability[i] <= 0.0 and pos.distance_to(player_positions[i] + Vector2(0, -12)) <= 13.0:
                player_health[i] = maxi(0, player_health[i] - 1)
                player_invulnerability[i] = 0.85
                removed = true
                break
        if removed:
            boss_projectiles.remove_at(k)
        else:
            projectile["pos"] = pos
            projectile["life"] = life
            boss_projectiles[k] = projectile

func _spawn_wave(first_wave: bool) -> void:
    enemy_attack_states = []
    enemy_attack_phase = []
    enemy_facing = []
    enemy_attack_count = []
    boss_cycle_step = []
    boss_projectiles.clear()
    # La primera oleada bloquea la camara desde el inicio.
    # Las siguientes permiten avanzar hasta que entren en pantalla.
    camera_locked_for_wave = first_wave
    if first_wave:
        # Primera oleada: los tres enemigos aparecen dentro de la pantalla inicial.
        enemies = [Vector2(220, 178), Vector2(265, 157), Vector2(305, 188)]
    else:
        # Las siguientes oleadas aparecen mas adelante, fuera de la vista.
        var furthest_player_x: float = player_positions[0].x
        for i in range(active_players):
            furthest_player_x = maxf(furthest_player_x, player_positions[i].x)
        var spawn_x := minf(furthest_player_x + 235.0, WORLD_WIDTH - 115.0)
        enemies = [
            Vector2(spawn_x, 178),
            Vector2(spawn_x + 42.0, 157),
            Vector2(spawn_x + 84.0, 188)
        ]

    if wave_number == TOTAL_WAVES:
        # La ultima oleada presenta un unico jefe con mucha mas resistencia.
        var boss_x := minf(player_positions[0].x + 235.0, WORLD_WIDTH - 70.0)
        for i in range(active_players):
            boss_x = maxf(boss_x, player_positions[i].x + 170.0)
        boss_x = minf(boss_x, WORLD_WIDTH - 55.0)
        enemies = [Vector2(boss_x, 178)]
        enemy_health = [20]
        enemy_max_health = [20]
        enemy_is_boss = [true]
        enemy_types = [2]
        enemy_attack_timers = [1.0]
    else:
        # La mezcla cambia entre oleadas para que no todos los rivales sean iguales.
        enemy_is_boss = [false, false, false]
        if wave_number == 1:
            enemy_types = [0, 1, 2]
        elif wave_number == 2:
            enemy_types = [1, 0, 1]
        elif wave_number == 3:
            enemy_types = [2, 1, 0]
        else:
            enemy_types = [2, 0, 2]
        enemy_health = []
        enemy_max_health = []
        for enemy_type in enemy_types:
            var hp := 2
            if enemy_type == 0:
                hp = 3
            elif enemy_type == 2:
                hp = 4
            enemy_health.append(hp)
            enemy_max_health.append(hp)
        enemy_attack_timers = [0.8, 1.2, 1.6]

    for j in range(enemies.size()):
        enemy_attack_states.append(0)
        enemy_attack_phase.append(0.0)
        enemy_facing.append(-1.0)
        enemy_attack_count.append(0)
        boss_cycle_step.append(0)

func _all_enemies_defeated() -> bool:
    for hp in enemy_health:
        if hp > 0:
            return false
    return true

func _remaining_enemies() -> int:
    var remaining := 0
    for hp in enemy_health:
        if hp > 0:
            remaining += 1
    return remaining

func _has_visible_enemies() -> bool:
    var view_left := camera_x
    var view_right := camera_x + VIEW_WIDTH
    for j in range(enemies.size()):
        if enemy_health[j] > 0:
            if enemies[j].x >= view_left - 12.0 and enemies[j].x <= view_right + 12.0:
                return true
    return false

func _update_camera(delta: float) -> void:
    if active_players <= 0:
        return

    # Durante el combate la camara queda fija. Tras limpiar la oleada,
    # avanza con el grupo hasta que aparece la siguiente oleada.
    if camera_locked_for_wave:
        return
    if _has_visible_enemies():
        camera_locked_for_wave = true
        return

    var min_x: float = player_positions[0].x
    var max_x: float = player_positions[0].x
    for i in range(active_players):
        min_x = minf(min_x, player_positions[i].x)
        max_x = maxf(max_x, player_positions[i].x)

    var group_center := (min_x + max_x) * 0.5
    var target_camera := group_center - VIEW_WIDTH * 0.5
    target_camera = clampf(target_camera, 0.0, WORLD_WIDTH - VIEW_WIDTH)
    camera_x = move_toward(camera_x, target_camera, 420.0 * delta)

func _hit_nearby_enemies(player_index: int, aerial: bool = false) -> void:
    var character_id: int = selected[player_index]
    var radius := 34.0
    if aerial:
        radius = 43.0
    elif character_id == 1:
        radius = 48.0
    elif character_id == 2:
        radius = 29.0
    for j in range(enemies.size()):
        if enemy_health[j] <= 0:
            continue
        var offset: Vector2 = enemies[j] - player_positions[player_index]
        var in_front: bool = offset.x * player_facing[player_index] >= -5.0
        var effective_radius := radius + (12.0 if enemy_is_boss[j] else 0.0)
        if in_front and player_positions[player_index].distance_to(enemies[j]) <= effective_radius:
            enemy_health[j] -= 1
            var push := 13.0 if not aerial else 17.0
            enemies[j].x = clampf(enemies[j].x + push * player_facing[player_index], 8.0, WORLD_WIDTH - 8.0)

func _draw() -> void:
    if mode == "players":
        _draw_player_count()
    elif mode == "select":
        _draw_selection()
    elif mode == "intro":
        _draw_level_intro()
    else:
        _draw_game()

func _draw_player_count() -> void:
    draw_rect(Rect2(0, 0, VIEW_WIDTH, 224), Color("#101b46"))
    draw_rect(Rect2(0, 0, VIEW_WIDTH, 34), Color("#172f77"))
    _set_draw_transform(Vector2(UI_CENTER_OFFSET, 0.0))
    _text("SAN LUIS A GOLPES", Vector2(10, 22), 16, Color("#ffe18a"))
    _text("MODO DE JUEGO", Vector2(10, 65), 11, Color.WHITE)
    _text("ELIGE CUANTOS JUGADORES PARTICIPARAN", Vector2(10, 88), 7, Color("#d8e3ff"))
    var labels := ["1 JUGADOR", "2 JUGADORES", "3 JUGADORES"]
    for i in range(3):
        var x := 18.0 + i * 101.0
        var box_color := Color("#e9bd55") if active_players == i + 1 else Color("#527bd1")
        draw_rect(Rect2(x, 112, 88, 48), Color("#202d62"))
        draw_rect(Rect2(x, 112, 88, 48), box_color, false, 2.0)
        _text(str(i + 1), Vector2(x + 38, 137), 17, Color.WHITE)
        _text(labels[i], Vector2(x + 7, 151), 6, Color("#d8e3ff"))
    _text("FLECHAS IZQ / DER PARA ELEGIR", Vector2(48, 184), 7, Color.WHITE)
    _text("ENTER O ESPACIO PARA CONTINUAR", Vector2(45, 201), 7, Color("#ffe18a"))
    _text("DESPUES CADA JUGADOR ELIGE SU PERSONAJE", Vector2(24, 217), 5, Color("#a9b8e8"))
    _set_draw_transform(Vector2.ZERO)

func _draw_selection() -> void:
    # Ilustracion original aprobada, compuesta para llenar la pantalla 16:9.
    # Los controles siguen funcionando; el borde indica el personaje elegido
    # por cada jugador y cambia a verde cuando confirma su seleccion.
    if selection_texture != null:
        draw_texture_rect(selection_texture, Rect2(0.0, 0.0, VIEW_WIDTH, 224.0), false)
    else:
        draw_rect(Rect2(0, 0, VIEW_WIDTH, 224), Color("#101b46"))
        _text("ERROR: NO SE ENCONTRO LA IMAGEN DE SELECCION", Vector2(15, 110), 7, Color.WHITE)

    # Limites de las tres tarjetas medidos sobre la imagen original 1672 x 941.
    var sx := VIEW_WIDTH / 1672.0
    var sy := 224.0 / 941.0
    var card_rects := [
        Rect2(46.0 * sx, 239.0 * sy, (552.0 - 46.0) * sx, (825.0 - 239.0) * sy),
        Rect2(578.0 * sx, 239.0 * sy, (1079.0 - 578.0) * sx, (825.0 - 239.0) * sy),
        Rect2(1106.0 * sx, 239.0 * sy, (1606.0 - 1106.0) * sx, (825.0 - 239.0) * sy)
    ]
    var cursor_colors := [Color("#ff5b5b"), Color("#58a0ff"), Color("#e4e8f2")]
    for player_index in range(active_players):
        var character_index: int = selected[player_index]
        var marker_color: Color = Color("#65f08b") if confirmed[player_index] else cursor_colors[player_index]
        var rect: Rect2 = card_rects[character_index]
        # Un pequeño desplazamiento separa visualmente los cursores si dos
        # jugadores eligen al mismo personaje.
        var inset := 2.0 + float(player_index) * 2.0
        draw_rect(rect.grow(-inset), marker_color, false, 2.2)

    # Sustituye los rótulos fijos P1/P2/P3 del arte por los jugadores que
    # realmente están apuntando a cada personaje en esta partida.
    var badge_backgrounds := [Color("#a91524"), Color("#0645a8"), Color("#505968")]
    var badge_source_x := [58.0, 590.0, 1118.0]
    for character_index in range(3):
        var badge_x: float = badge_source_x[character_index] * sx
        var badge_y := 254.0 * sy
        var badge_rect := Rect2(badge_x, badge_y, 37.0, 12.0)
        var label := ""
        var badge_color := Color("#f2f2f2")
        for player_index in range(active_players):
            if selected[player_index] == character_index:
                if label != "":
                    label += "+"
                label += "P%d" % (player_index + 1)
                badge_color = Color("#65f08b") if confirmed[player_index] else cursor_colors[player_index]
        if label == "":
            label = "LIBRE"
        draw_rect(badge_rect, badge_backgrounds[character_index], true)
        draw_rect(badge_rect, badge_color, false, 0.8)
        _set_draw_transform(Vector2.ZERO)
        _text(label, Vector2(badge_x + 2.0, badge_y + 8.8), 4, Color.WHITE)

    # Ayuda contextual para que los controles de los tres jugadores sigan claros.
    _set_draw_transform(Vector2(UI_CENTER_OFFSET, 0.0))
    if active_players >= 2:
        _text("P1 FLECHAS + ENTER   P2 A/D + G", Vector2(31, 219), 4, Color("#fff2a6"))
    if active_players >= 3:
        _text("P3 J/L + U", Vector2(253, 219), 4, Color("#fff2a6"))
    _set_draw_transform(Vector2.ZERO)

func _draw_portrait(center: Vector2, character_id: int) -> void:
    var c: Color = COLORS[character_id]
    draw_rect(Rect2(center.x - 19, center.y - 23, 38, 48), Color("#20243a"))
    draw_rect(Rect2(center.x - 11, center.y - 20, 22, 21), Color("#e5b58d"))
    draw_rect(Rect2(center.x - 12, center.y - 23, 24, 8), Color("#30251f"))
    if character_id == 0:
        draw_rect(Rect2(center.x - 13, center.y - 4, 26, 22), c)
        draw_rect(Rect2(center.x - 13, center.y - 14, 26, 5), Color("#24202a"))
        draw_rect(Rect2(center.x - 12, center.y - 13, 10, 5), Color("#c6d7e8"), false, 1.0)
        draw_rect(Rect2(center.x + 2, center.y - 13, 10, 5), Color("#c6d7e8"), false, 1.0)
    elif character_id == 1:
        draw_rect(Rect2(center.x - 15, center.y - 4, 30, 22), c)
        draw_rect(Rect2(center.x - 12, center.y - 13, 24, 5), Color("#c6d7e8"), false, 1.0)
    else:
        draw_rect(Rect2(center.x - 13, center.y - 4, 26, 22), c)
        draw_rect(Rect2(center.x - 16, center.y - 25, 32, 7), Color("#f0f0f0"))
        draw_rect(Rect2(center.x + 7, center.y - 18, 9, 3), Color("#f0f0f0"))

func _draw_level_intro() -> void:
    # Conserva el escenario y los personajes al fondo, pero los oscurece
    # para dar protagonismo al titulo del nivel.
    _draw_game()

    var fade := 1.0
    if level_intro_time < 0.55:
        fade = clampf(level_intro_time / 0.55, 0.0, 1.0)
    var panel_alpha := 0.90 * fade
    draw_rect(Rect2(0, 0, VIEW_WIDTH, 224), Color(0.035, 0.055, 0.12, panel_alpha))
    draw_rect(Rect2(0, 77, VIEW_WIDTH, 70), Color(0.08, 0.13, 0.25, 0.92 * fade))
    draw_rect(Rect2(0, 77, VIEW_WIDTH, 2), Color(0.91, 0.72, 0.34, fade))
    draw_rect(Rect2(0, 145, VIEW_WIDTH, 2), Color(0.91, 0.72, 0.34, fade))

    _set_draw_transform(Vector2(UI_CENTER_OFFSET, 0.0))
    _text("SAN LUIS A GOLPES", Vector2(87, 65), 8, Color(0.78, 0.84, 0.96, fade))
    _text("NIVEL 1", Vector2(137, 99), 8, Color(1.0, 0.83, 0.45, fade))
    _text("CENTRO HISTORICO", Vector2(73, 126), 15, Color(1.0, 0.96, 0.83, fade))
    _text("SAN LUIS POTOSI", Vector2(119, 165), 7, Color(0.82, 0.88, 1.0, fade))
    _set_draw_transform(Vector2.ZERO)

func _draw_game() -> void:
    # El mundo se desplaza bajo una camara compartida; la interfaz queda fija.
    _set_draw_transform(Vector2(-camera_x, 0.0))
    _draw_stage_background()

    for j in range(enemies.size()):
        if enemy_health[j] > 0:
            var shadow_size := 17.0 if enemy_is_boss[j] else 10.0
            _draw_shadow(enemies[j] + Vector2(0, 15), shadow_size)
            _draw_enemy(enemies[j], enemy_health[j], enemy_max_health[j], enemy_is_boss[j], enemy_types[j], enemy_attack_states[j], enemy_facing[j])

    for projectile in boss_projectiles:
        var projectile_pos: Vector2 = projectile["pos"]
        draw_circle(projectile_pos, 5.0, Color("#241d2b"))
        draw_circle(projectile_pos + Vector2(-1.0, -1.0), 3.0, Color("#e3b45d"))
        draw_line(projectile_pos + Vector2(-5, 0), projectile_pos + Vector2(-10, -2), Color("#fff0a0"), 1.5)

    for i in range(active_players):
        _draw_shadow(player_positions[i] + Vector2(0, 15))
        var visual_position: Vector2 = player_positions[i] - Vector2(0, jump_height[i])
        _draw_player(visual_position, selected[i], i, attack_flash[i] > 0.0 or jump_attack_flash[i] > 0.0, player_facing[i], player_moving[i], jump_height[i] > 1.0, player_invulnerability[i] > 0.0)
        _draw_health_bar(player_positions[i] + Vector2(-12, -43), player_health[i], 5, Color("#64e477"))
        if player_invulnerability[i] > 0.0 and int(elapsed * 12.0) % 2 == 0:
            draw_rect(Rect2(player_positions[i].x - 13, player_positions[i].y - 30, 26, 47), Color(1, 1, 1, 0.18), false, 1.0)

    # La interfaz se centra en el lienzo panoramico sin deformar el mundo.
    _set_draw_transform(Vector2(UI_CENTER_OFFSET, 0.0))
    _text("ALEX: VIDA", Vector2(7, 25), 6, Color.WHITE)
    _draw_health_bar(Vector2(7, 30), player_health[0], 5, Color("#64e477"))
    if wave_number == TOTAL_WAVES and _remaining_enemies() > 0:
        _text("JEFE FINAL", Vector2(112, 8), 6, Color("#ffcf70"))
        draw_rect(Rect2(111, 12, 94, 7), Color("#241d2b"))
        var boss_ratio := float(enemy_health[0]) / float(enemy_max_health[0])
        draw_rect(Rect2(112, 13, 92.0 * boss_ratio, 5), Color("#ed454d"))
        draw_rect(Rect2(111, 12, 94, 7), Color("#ffe0a0"), false, 1.0)
    else:
        _text("OLEADA %d / %d" % [wave_number, TOTAL_WAVES], Vector2(126, 25), 6, Color("#ffe18a"))
        _text("ENEMIGOS: %d / 3" % [_remaining_enemies()], Vector2(235, 25), 6, Color("#ffe18a"))
    _text("ESC: VOLVER AL MENU", Vector2(203, 12), 5, Color.WHITE)

    if game_message != "":
        draw_rect(Rect2(18, 88, 284, 48), Color("#101b46"))
        draw_rect(Rect2(18, 88, 284, 48), Color("#ffe18a"), false, 2.0)
        _text(game_message, Vector2(29, 108), 8, Color.WHITE)
        _text("ENTER PARA VOLVER AL MENU", Vector2(67, 124), 6, Color("#ffe18a"))
    _text("FLECHAS: MOVER  ESPACIO: COMBO  Z: SALTO", Vector2(8, 215), 5, Color.WHITE)
    _set_draw_transform(Vector2.ZERO)

func _draw_stage_background() -> void:
    # Fachadas urbanas cercanas: el edificio llena el encuadre y elimina
    # el cielo visible. La calle usa planos ortogonales para sugerir profundidad.
    var stone_colors := [
        Color("#c69a79"), Color("#d4b58e"), Color("#a97565"),
        Color("#d0bd9b"), Color("#b88b70"), Color("#c9a27f"), Color("#927568")
    ]
    var iron := Color("#343943")
    var trim := Color("#ead1a8")

    # Masa continua de ciudad: no queda una franja de cielo sobre las casas.
    draw_rect(Rect2(0, 0, WORLD_WIDTH, 153), Color("#79675b"))
    for section in range(5):
        var sx: float = float(section) * 320.0
        var wall: Color = stone_colors[(section + 2) % stone_colors.size()]
        draw_rect(Rect2(sx, 0, 320, 151), wall)
        # Medianeras y cambios de plano entre edificios.
        draw_rect(Rect2(sx, 0, 9, 151), wall.darkened(0.25))
        draw_rect(Rect2(sx + 310, 0, 10, 151), wall.darkened(0.30))
        draw_rect(Rect2(sx + 8, 0, 304, 7), trim.darkened(0.12))
        draw_rect(Rect2(sx + 8, 7, 304, 3), wall.darkened(0.20))

        if section == 1:
            # Edificio Ipina: fachada completa y cercana, con planta baja porticada.
            _draw_ipina_arcade(sx + 30.0, 5.0, 260.0, 146.0)
            draw_rect(Rect2(sx + 30, 111, 260, 40), Color("#765746"))
            for shop in range(5):
                var shop_x: float = sx + 39.0 + float(shop) * 51.0
                draw_rect(Rect2(shop_x, 116, 42, 31), Color("#34495d"))
                draw_rect(Rect2(shop_x + 3, 119, 36, 25), Color("#8d6a50"))
                draw_rect(Rect2(shop_x, 113, 42, 4), trim)
        elif section == 2:
            # Plaza de Armas: templo monumental ocupa el fondo completo.
            _draw_barroque_church(sx + 34.0, -2.0, 252.0, 153.0)
            _draw_narrow_facade(sx + 2.0, 27.0, 42.0, 124.0, stone_colors[1], 0)
            _draw_narrow_facade(sx + 276.0, 22.0, 42.0, 129.0, stone_colors[3], 2)
        elif section == 4:
            # Aranzazu: templo y fachadas laterales altas, sin cielo abierto.
            _draw_barroque_church(sx + 67.0, 4.0, 186.0, 147.0)
            _draw_narrow_facade(sx + 1.0, 15.0, 70.0, 136.0, stone_colors[2], 1)
            _draw_narrow_facade(sx + 249.0, 19.0, 70.0, 132.0, stone_colors[5], 0)
        else:
            # Cuadras comerciales: fachadas altas, balcones y locales a nivel calle.
            _draw_narrow_facade(sx + 2.0, 12.0, 72.0, 139.0, stone_colors[(section + 1) % stone_colors.size()], 0)
            _draw_narrow_facade(sx + 78.0, 1.0, 132.0, 150.0, stone_colors[(section + 3) % stone_colors.size()], 2)
            _draw_narrow_facade(sx + 214.0, 18.0, 104.0, 133.0, stone_colors[(section + 4) % stone_colors.size()], 1)
            # Toldos y escaparates hacen que la planta baja se sienta próxima.
            for shop in range(3):
                var shop_x: float = sx + 8.0 + float(shop) * 103.0
                draw_rect(Rect2(shop_x, 111, 91, 7), Color("#9d3f35") if shop % 2 == 0 else Color("#d6bd91"))
                draw_rect(Rect2(shop_x + 4, 119, 83, 28), Color("#34495d"))
                draw_rect(Rect2(shop_x + 7, 122, 77, 22), Color("#80634d"))

        # Cornisas, placas, faroles y cableado a la altura de la calle.
        draw_rect(Rect2(sx + 8, 103, 304, 4), trim)
        for lamp_index in range(2):
            var lx: float = sx + 76.0 + float(lamp_index) * 166.0
            draw_line(Vector2(lx, 91), Vector2(lx, 126), iron, 2.0)
            draw_line(Vector2(lx - 6, 91), Vector2(lx + 5, 91), iron, 2.0)
            draw_rect(Rect2(lx - 4, 80, 8, 11), Color("#e7c77f"))
            draw_rect(Rect2(lx - 2, 82, 4, 7), Color("#fff0b8"))
            draw_rect(Rect2(lx - 6, 78, 12, 2), iron)
        draw_line(Vector2(sx + 8, 16), Vector2(sx + 309, 20), iron.darkened(0.1), 1.0)
        draw_rect(Rect2(sx + 128, 86, 64, 10), Color("#354e68"))
        if section == 1:
            _text("EDIFICIO IPINA", Vector2(sx + 134, 93), 5, Color("#f5e7c9"))
        elif section == 2:
            _text("PLAZA DE ARMAS", Vector2(sx + 130, 93), 5, Color("#f5e7c9"))
        else:
            _text("SAN LUIS POTOSI", Vector2(sx + 132, 93), 5, Color("#f5e7c9"))

    # Banqueta y guarnicion separan el plano vertical de las fachadas.
    draw_rect(Rect2(0, 148, WORLD_WIDTH, 7), Color("#d8bd98"))
    draw_rect(Rect2(0, 155, WORLD_WIDTH, 4), Color("#927b6a"))
    for x in range(0, 1601, 24):
        draw_line(Vector2(float(x), 149), Vector2(float(x), 155), Color("#ae9275"), 1.0)

    # Piso ortogonal: franjas transversales y juntas convergen hacia el fondo.
    draw_rect(Rect2(0, 159, WORLD_WIDTH, 65), Color("#484957"))
    draw_rect(Rect2(0, 159, WORLD_WIDTH, 2), Color("#77717a"))
    for y in [166.0, 176.0, 190.0, 208.0, 223.0]:
        draw_line(Vector2(0, y), Vector2(WORLD_WIDTH, y), Color("#5b5964"), 1.0)
    # Lineas longitudinales inclinadas: el suelo gana profundidad hacia el horizonte.
    for x in range(-180, 1801, 90):
        draw_line(Vector2(float(x), 160), Vector2(float(x - 115), 224), Color("#5c5a65"), 1.0)
    # Losetas en perspectiva, mas estrechas al fondo y amplias en primer plano.
    for row in range(4):
        var y: float = 166.0 + float(row) * 15.0
        var spread: float = 12.0 + float(row) * 23.0
        for x in range(-160, 1801, int(74 + row * 18)):
            draw_line(Vector2(float(x), y), Vector2(float(x + spread), y + 7.0), Color("#555561"), 1.0)

    # Bordes de calle en fuga: sugieren profundidad lateral sin perspectiva isometrica.
    draw_line(Vector2(0, 159), Vector2(WORLD_WIDTH, 159), Color("#302f3a"), 2.0)


func _draw_narrow_facade(x: float, top: float, width: float, height: float, wall: Color, style: int) -> void:
    var base_y: float = top + height
    draw_rect(Rect2(x, top, width, height), wall)
    draw_rect(Rect2(x + width - 5.0, top, 5.0, height), wall.darkened(0.24))
    draw_rect(Rect2(x - 2.0, top - 4.0, width + 4.0, 5.0), Color("#e7cba2"))
    draw_rect(Rect2(x + 3.0, top + 5.0, width - 6.0, 2.0), wall.darkened(0.2))
    # Ventanas proporcionadas segun el ancho real de cada edificio.
    var window_width: float = clampf((width - 18.0) / 2.0, 13.0, 23.0)
    var gap: float = width - (window_width * 2.0)
    for i in range(2):
        var wx: float = x + gap * 0.5 + float(i) * (window_width + gap * 0.5)
        var wy: float = top + 16.0
        draw_rect(Rect2(wx - 2.0, wy - 2.0, window_width + 4.0, 26.0), Color("#71564a"))
        draw_rect(Rect2(wx, wy, window_width, 22.0), Color("#344c62"))
        draw_rect(Rect2(wx + 2.0, wy + 2.0, maxf(3.0, window_width * 0.35), 18.0), Color("#71899a"))
        draw_rect(Rect2(wx + window_width * 0.5, wy, 2.0, 22.0), Color("#ddc39d"))
        draw_rect(Rect2(wx - 3.0, wy + 22.0, window_width + 6.0, 3.0), Color("#e9d1aa"))
        if style != 0 or i == 0:
            draw_rect(Rect2(wx - 3.0, wy + 26.0, window_width + 6.0, 2.0), Color("#343943"))
            for rail in range(3):
                var rx: float = wx + float(rail) * window_width * 0.4
                draw_line(Vector2(rx, wy + 27.0), Vector2(rx, wy + 34.0), Color("#343943"), 1.0)
    # Acceso y zoclo de cantera.
    var door_width: float = clampf(width * 0.28, 12.0, 22.0)
    draw_rect(Rect2(x + (width - door_width) * 0.5, base_y - 30.0, door_width, 30.0), Color("#493a35"))
    draw_rect(Rect2(x + (width - door_width) * 0.5 + 3.0, base_y - 27.0, door_width - 6.0, 27.0), Color("#8c6247"))
    draw_rect(Rect2(x, base_y - 3.0, width, 3.0), Color("#e1c39b"))
    if style == 2:
        draw_rect(Rect2(x + 2.0, top - 9.0, width - 4.0, 4.0), Color("#e9d4b1"))
        draw_rect(Rect2(x + 5.0, top - 13.0, width - 10.0, 3.0), wall.lightened(0.18))


func _draw_ipina_arcade(x: float, top: float, width: float, height: float) -> void:
    var wall := Color("#c9a27e")
    var dark := Color("#57463e")
    draw_rect(Rect2(x, top, width, height), wall)
    draw_rect(Rect2(x + 5.0, top + 5.0, width - 10.0, 4.0), Color("#ead2aa"))
    draw_rect(Rect2(x, top + 34.0, width, 5.0), Color("#ead2aa"))
    draw_rect(Rect2(x, top + 96.0, width, 5.0), Color("#9d765d"))
    # Planta alta con ventanas y balcones.
    for i in range(5):
        var wx: float = x + 13.0 + float(i) * 41.0
        draw_rect(Rect2(wx, top + 13.0, 23.0, 19.0), Color("#71564a"))
        draw_rect(Rect2(wx + 3.0, top + 16.0, 17.0, 13.0), Color("#40576b"))
        draw_rect(Rect2(wx + 2.0, top + 30.0, 19.0, 2.0), Color("#f0d8b1"))
        draw_line(Vector2(wx + 2.0, top + 33.0), Vector2(wx + 21.0, top + 33.0), Color("#343943"), 1.0)
    # Cinco vanos con arco y pilares de cantera.
    for i in range(5):
        var ax: float = x + 12.0 + float(i) * 41.0
        draw_rect(Rect2(ax, top + 53.0, 29.0, 43.0), dark)
        draw_arc(Vector2(ax + 14.5, top + 54.0), 14.5, PI, TAU, 12, Color("#ead2aa"), 3.0)
        draw_rect(Rect2(ax + 4.0, top + 61.0, 21.0, 35.0), Color("#34495d"))
        draw_rect(Rect2(ax + 2.0, top + 52.0, 4.0, 47.0), Color("#e7cda5"))
        draw_rect(Rect2(ax + 24.0, top + 52.0, 4.0, 47.0), Color("#e7cda5"))
        draw_rect(Rect2(ax - 2.0, top + 96.0, 33.0, 5.0), Color("#e7cda5"))
    draw_rect(Rect2(x - 4.0, top + 36.0, width + 8.0, 4.0), Color("#f0d9b4"))
    draw_rect(Rect2(x - 5.0, top + 101.0, width + 10.0, 5.0), Color("#e2c39a"))
    draw_rect(Rect2(x + 2.0, top + 7.0, width - 4.0, 3.0), Color("#9b765d"))


func _draw_barroque_church(x: float, top: float, width: float, height: float) -> void:
    var stone := Color("#d0b18b")
    var light := Color("#f0d7ae")
    var shade := Color("#9d765e")
    var center: float = x + width * 0.5
    # Cuerpo principal y remates escalonados.
    draw_rect(Rect2(x + width * 0.19, top + 42.0, width * 0.62, height - 42.0), stone)
    draw_rect(Rect2(x + width * 0.15, top + 38.0, width * 0.70, 6.0), light)
    draw_rect(Rect2(x + width * 0.23, top + 31.0, width * 0.54, 5.0), shade)
    # Torres laterales, campanarios y pinaculos.
    for side in range(2):
        var tx: float = x + 5.0 if side == 0 else x + width - 37.0
        draw_rect(Rect2(tx, top + 13.0, 32.0, height - 13.0), stone)
        draw_rect(Rect2(tx - 3.0, top + 10.0, 38.0, 5.0), light)
        draw_rect(Rect2(tx + 5.0, top + 20.0, 22.0, 28.0), shade)
        draw_rect(Rect2(tx + 9.0, top + 24.0, 14.0, 20.0), Color("#394d61"))
        draw_arc(Vector2(tx + 16.0, top + 25.0), 7.0, PI, TAU, 10, light, 2.0)
        draw_rect(Rect2(tx - 2.0, top + 48.0, 36.0, 4.0), light)
        draw_line(Vector2(tx + 16.0, top + 3.0), Vector2(tx + 16.0, top + 10.0), shade, 2.0)
        draw_line(Vector2(tx + 11.0, top + 6.0), Vector2(tx + 21.0, top + 6.0), shade, 2.0)
    # Fronton central, roseton y ornamentacion barroca.
    draw_rect(Rect2(center - width * 0.22, top + 17.0, width * 0.44, 18.0), stone)
    draw_arc(Vector2(center, top + 27.0), width * 0.19, PI, TAU, 16, light, 3.0)
    draw_circle(Vector2(center, top + 53.0), 10.0, shade)
    draw_circle(Vector2(center, top + 53.0), 7.0, Color("#53677a"))
    draw_circle(Vector2(center, top + 53.0), 3.0, Color("#d9c49e"))
    for i in range(5):
        var ornament_x: float = x + width * 0.29 + float(i) * width * 0.105
        draw_circle(Vector2(ornament_x, top + 75.0), 2.0, light)
    # Portada con columnas, nicho y puerta de madera.
    draw_rect(Rect2(center - 25.0, top + 70.0, 50.0, height - 70.0), shade)
    draw_rect(Rect2(center - 19.0, top + 76.0, 38.0, height - 76.0), Color("#493c39"))
    draw_arc(Vector2(center, top + 77.0), 19.0, PI, TAU, 12, light, 3.0)
    draw_rect(Rect2(center - 3.0, top + 91.0, 6.0, height - 91.0), Color("#8e654a"))
    for col in [-29.0, 25.0]:
        draw_rect(Rect2(center + col, top + 73.0, 4.0, height - 73.0), light)
        draw_rect(Rect2(center + col - 3.0, top + 70.0, 10.0, 4.0), light)
    draw_rect(Rect2(x + width * 0.16, top + height - 5.0, width * 0.68, 5.0), Color("#e8cda5"))

func _draw_shadow(center: Vector2, shadow_width: float = 10.0) -> void:
    var points := PackedVector2Array()
    for point_index in range(16):
        var angle := TAU * float(point_index) / 16.0
        points.append(center + Vector2(cos(angle) * shadow_width, sin(angle) * shadow_width * 0.2))
    draw_colored_polygon(points, Color(0, 0, 0, 0.28))

func _defeated_count() -> int:
    var count := 0
    for hp in enemy_health:
        if hp <= 0:
            count += 1
    return count

func _draw_health_bar(pos: Vector2, hp: int, maximum: int, color: Color) -> void:
    draw_rect(Rect2(pos.x, pos.y, 24, 4), Color("#241d2b"))
    if hp > 0:
        draw_rect(Rect2(pos.x + 1, pos.y + 1, 22.0 * float(hp) / float(maximum), 2), color)

func _draw_limb(start: Vector2, finish: Vector2, thickness: float, color: Color, joint_color: Color) -> void:
    # Segmentos articulados: una linea gruesa y circulos en las articulaciones.
    draw_line(start, finish, color, thickness, false)
    draw_circle(start, thickness * 0.5, joint_color)
    draw_circle(finish, thickness * 0.5, color)

func _draw_alex_sprite(pos: Vector2, player_index: int, attacking: bool, facing: float, moving: bool, jumping: bool, hurt: bool) -> void:
    var state := "idle"
    if hurt:
        # La reaccion al impacto pasa naturalmente a la animacion de recuperacion.
        state = "hit" if player_invulnerability[player_index] > 0.50 else "recover"
    elif jumping and attacking:
        state = "kick"
    elif jumping:
        state = "jump"
    elif attacking:
        state = "kick" if combo_stage[player_index] == 3 else "punch"
    elif moving:
        state = "walk"

    var texture_key := state if facing >= 0.0 else state + "_left"
    var frames: Array = alex_sprites.get(texture_key, [])
    if frames.is_empty():
        frames = alex_sprites.get("idle", [])
    if frames.is_empty():
        return

    var frame_index := 0
    match state:
        "idle":
            frame_index = int(elapsed * 4.0) % frames.size()
        "walk":
            frame_index = int(elapsed * 10.0) % frames.size()
        "jump":
            frame_index = int(elapsed * 8.0) % frames.size()
        "punch":
            var progress := clampf(1.0 - attack_flash[player_index] / 0.36, 0.0, 1.0)
            frame_index = mini(int(progress * frames.size()), frames.size() - 1)
        "kick":
            var attack_progress := clampf(1.0 - maxf(attack_flash[player_index], jump_attack_flash[player_index]) / 0.36, 0.0, 1.0)
            frame_index = mini(int(attack_progress * frames.size()), frames.size() - 1)
        "hit":
            var hit_progress := clampf((0.80 - player_invulnerability[player_index]) / 0.30, 0.0, 1.0)
            frame_index = mini(int(hit_progress * frames.size()), frames.size() - 1)
        "recover":
            var recover_progress := clampf((0.50 - player_invulnerability[player_index]) / 0.50, 0.0, 1.0)
            frame_index = mini(int(recover_progress * frames.size()), frames.size() - 1)

    var sprite: Texture2D = frames[frame_index]
    # El lienzo de cada fotograma comparte el mismo tamaño y la misma linea de suelo.
    draw_texture_rect(sprite, Rect2(pos.x - 17.0, pos.y - 43.0, 34.0, 43.0), false)
    _text("P%d ALEX" % (player_index + 1), Vector2(pos.x - 18.0, pos.y - 47.0), 6, Color("#fff5dc"))

func _draw_alex_procedural(pos: Vector2, player_index: int, attacking: bool, facing: float, moving: bool, jumping: bool, hurt: bool) -> void:
    # El punto pos es el ancla del suelo. Los tenis terminan exactamente en
    # pos.y + 15, alineados con la sombra y con los demas personajes.
    var p: Vector2 = pos
    var side: float = 1.0 if facing >= 0.0 else -1.0
    var phase: float = elapsed * 10.0 + float(player_index) * 1.4
    var stride: float = sin(phase) * 2.2 if moving and not attacking else 0.0
    var bob: float = absf(sin(phase)) * 0.7 if moving and not attacking else 0.0

    var red := Color("#c92f3b")
    var red_light := Color("#f05a58")
    var red_dark := Color("#792633")
    var denim := Color("#31547f")
    var denim_light := Color("#5278a5")
    var denim_dark := Color("#1d3454")
    var skin := Color("#e4b18a")
    var skin_light := Color("#f2c69f")
    var skin_dark := Color("#a96650")
    var ink := Color("#171c29")
    var hair := Color("#28232a")

    # Piernas cortas y conectadas a la cintura; ambos pies comparten suelo.
    var hip_left := Vector2(p.x - 4.0, p.y + 2.0 - bob)
    var hip_right := Vector2(p.x + 4.0, p.y + 2.0 - bob)
    var knee_left := Vector2(p.x - 5.0 + stride, p.y + 8.0 - bob)
    var knee_right := Vector2(p.x + 5.0 - stride, p.y + 8.0 - bob)
    var ankle_left := Vector2(p.x - 6.0 + stride, p.y + 12.0 - bob)
    var ankle_right := Vector2(p.x + 6.0 - stride, p.y + 12.0 - bob)
    _draw_limb(hip_left, knee_left, 5.8, denim_dark, denim_light)
    _draw_limb(knee_left, ankle_left, 5.0, denim, denim_light)
    _draw_limb(hip_right, knee_right, 5.8, denim, denim_light)
    _draw_limb(knee_right, ankle_right, 5.0, denim_dark, denim)
    draw_line(knee_left + Vector2(-1.0, 0.0), ankle_left + Vector2(-1.0, 0.0), denim_light, 1.0)
    draw_line(knee_right + Vector2(1.0, 0.0), ankle_right + Vector2(1.0, 0.0), denim_light, 1.0)
    draw_rect(Rect2(ankle_left.x - 4.5, p.y + 11.0 - bob, 9.0, 4.0), ink)
    draw_rect(Rect2(ankle_right.x - 4.5, p.y + 11.0 - bob, 9.0, 4.0), ink)
    draw_rect(Rect2(ankle_left.x - 3.5, p.y + 11.0 - bob, 6.0, 1.0), Color("#aab6c4"))
    draw_rect(Rect2(ankle_right.x - 3.5, p.y + 11.0 - bob, 6.0, 1.0), Color("#aab6c4"))
    draw_rect(Rect2(ankle_left.x - 4.0, p.y + 14.0 - bob, 8.0, 1.0), Color("#e0d7c5"))
    draw_rect(Rect2(ankle_right.x - 4.0, p.y + 14.0 - bob, 8.0, 1.0), Color("#e0d7c5"))

    # Brazo posterior, detrás del cuerpo.
    var back_shoulder := Vector2(p.x - side * 7.0, p.y - 22.0 - bob)
    var back_elbow := Vector2(p.x - side * 11.0, p.y - 13.0 - bob + stride * 0.2)
    var back_hand := Vector2(p.x - side * 9.0, p.y - 5.0 - bob + stride * 0.2)
    _draw_limb(back_shoulder, back_elbow, 5.2, red_dark, red)
    _draw_limb(back_elbow, back_hand, 4.2, skin_dark, skin)

    # Polo: baja hasta la cintura y se superpone ligeramente al pantalon.
    var torso_top: float = p.y - 25.0 - bob
    draw_colored_polygon(PackedVector2Array([
        Vector2(p.x - 8.0, torso_top + 2.0), Vector2(p.x - 5.0, torso_top),
        Vector2(p.x + 5.0, torso_top), Vector2(p.x + 8.0, torso_top + 2.0),
        Vector2(p.x + 7.0, p.y + 3.0 - bob), Vector2(p.x - 7.0, p.y + 3.0 - bob)
    ]), ink)
    draw_colored_polygon(PackedVector2Array([
        Vector2(p.x - 7.0, torso_top + 3.0), Vector2(p.x - 4.0, torso_top + 1.0),
        Vector2(p.x + 4.0, torso_top + 1.0), Vector2(p.x + 7.0, torso_top + 3.0),
        Vector2(p.x + 6.0, p.y + 2.0 - bob), Vector2(p.x - 6.0, p.y + 2.0 - bob)
    ]), red)
    draw_line(Vector2(p.x - 5.0, torso_top + 5.0), Vector2(p.x - 5.0, p.y - 1.0 - bob), red_light, 1.5)
    draw_line(Vector2(p.x + 5.0, torso_top + 5.0), Vector2(p.x + 5.0, p.y - 1.0 - bob), red_dark, 1.5)
    draw_colored_polygon(PackedVector2Array([
        Vector2(p.x - 3.0, torso_top + 1.0), Vector2(p.x, torso_top + 6.0),
        Vector2(p.x + 3.0, torso_top + 1.0), Vector2(p.x + 2.0, torso_top + 8.0),
        Vector2(p.x - 2.0, torso_top + 8.0)
    ]), Color("#eee2d0"))
    draw_line(Vector2(p.x, torso_top + 8.0), Vector2(p.x, p.y - 1.0 - bob), red_dark, 1.0)
    draw_rect(Rect2(p.x - 7.0, p.y + 0.5 - bob, 14.0, 2.0), Color("#252a35"))

    # Cuello y cabeza compactos, unidos al cuello de la polo.
    draw_rect(Rect2(p.x - 2.5, p.y - 28.0 - bob, 5.0, 6.0), skin_dark)
    draw_rect(Rect2(p.x - 2.0, p.y - 27.0 - bob, 4.0, 5.0), skin)
    var head_y: float = p.y - 39.0 - bob
    draw_rect(Rect2(p.x - 7.0, head_y, 14.0, 14.0), ink)
    draw_rect(Rect2(p.x - 6.0, head_y + 1.0, 12.0, 12.0), skin)
    draw_rect(Rect2(p.x - 6.0, head_y, 12.0, 4.0), hair)
    draw_rect(Rect2(p.x - 8.0, head_y + 2.0, 3.0, 6.0), hair)
    draw_rect(Rect2(p.x + 5.0, head_y + 2.0, 3.0, 6.0), hair)
    draw_rect(Rect2(p.x - 4.0, head_y + 1.0, 5.0, 2.0), Color("#44333a"))
    draw_rect(Rect2(p.x + side * 6.0, head_y + 6.0, 2.0, 3.0), skin_dark)
    draw_rect(Rect2(p.x - 4.0, head_y + 10.0, 8.0, 2.0), hair)
    draw_rect(Rect2(p.x - 3.0, head_y + 9.0, 6.0, 2.0), Color("#3a2b2a"))
    # Lentes negros, cristales y puente.
    draw_rect(Rect2(p.x - 6.0, head_y + 5.0, 5.0, 4.0), ink, false, 1.0)
    draw_rect(Rect2(p.x + 1.0, head_y + 5.0, 5.0, 4.0), ink, false, 1.0)
    draw_rect(Rect2(p.x - 5.0, head_y + 6.0, 3.0, 2.0), Color("#9bb5c2"))
    draw_rect(Rect2(p.x + 2.0, head_y + 6.0, 3.0, 2.0), Color("#9bb5c2"))
    draw_line(Vector2(p.x - 1.0, head_y + 7.0), Vector2(p.x + 1.0, head_y + 7.0), ink, 1.2)

    # Brazo delantero; se proyecta hacia delante al atacar.
    var front_shoulder := Vector2(p.x + side * 7.0, p.y - 22.0 - bob)
    var front_elbow := Vector2(p.x + side * (10.0 if not attacking else 13.0), p.y - 14.0 - bob)
    var front_hand := Vector2(p.x + side * (10.0 if not attacking else 22.0), p.y - 6.0 - bob)
    if attacking:
        front_elbow = Vector2(p.x + side * 13.0, p.y - 19.0 - bob)
        front_hand = Vector2(p.x + side * 22.0, p.y - 18.0 - bob)
    _draw_limb(front_shoulder, front_elbow, 5.2, red, red_light)
    _draw_limb(front_elbow, front_hand, 4.2, skin_dark, skin_light)
    draw_circle(front_hand, 2.6, skin)
    if attacking:
        draw_line(front_hand + Vector2(side * 3.0, -1.0), front_hand + Vector2(side * 8.0, -1.0), Color("#fff08a"), 2.0)
        draw_line(front_hand + Vector2(side * 4.0, -4.0), front_hand + Vector2(side * 8.0, -6.0), Color.WHITE, 1.0)

    if hurt:
        draw_rect(Rect2(p.x - 11.0, p.y - 36.0 - bob, 22.0, 48.0), Color(1, 1, 1, 0.10), false, 1.0)
    _text("P%d ALEX" % (player_index + 1), Vector2(p.x - 18.0, p.y - 43.0 - bob), 6, Color("#fff5dc"))

func _draw_player(pos: Vector2, character_id: int, player_index: int, attacking: bool, facing: float, moving: bool = false, jumping: bool = false, hurt: bool = false) -> void:
    if character_id == 0:
        _draw_alex_procedural(pos, player_index, attacking, facing, moving, jumping, hurt)
        return
    var main_color: Color = COLORS[character_id]
    var dark_color := main_color.darkened(0.38)
    var light_color := main_color.lightened(0.28)
    var skin := Color("#e5b58d")
    var skin_shadow := Color("#b9785e")
    var pants := Color("#31517a")
    if character_id == 1:
        pants = Color("#b6a17b")
    var p := pos
    var side := 1.0 if facing >= 0.0 else -1.0
    var walk := sin(elapsed * 9.0 + float(player_index) * 1.7) * 1.6
    if attacking:
        walk = 0.0

    # Piernas: muslos, rodillas, pantorrillas y zapatos separados.
    var hip_left := p + Vector2(-4.0, 4.0)
    var hip_right := p + Vector2(4.0, 4.0)
    var knee_left := p + Vector2(-5.0 + walk, 10.0)
    var knee_right := p + Vector2(5.0 - walk, 10.0)
    var foot_left := p + Vector2(-7.0 + walk, 15.0)
    var foot_right := p + Vector2(7.0 - walk, 15.0)
    _draw_limb(hip_left, knee_left, 5.0, pants.darkened(0.12), pants.lightened(0.12))
    _draw_limb(knee_left, foot_left, 4.5, pants, pants.darkened(0.08))
    _draw_limb(hip_right, knee_right, 5.0, pants, pants.lightened(0.12))
    _draw_limb(knee_right, foot_right, 4.5, pants.darkened(0.08), pants)
    draw_rect(Rect2(foot_left.x - 4.0, foot_left.y - 1.0, 8.0, 3.5), Color("#20232e"))
    draw_rect(Rect2(foot_right.x - 4.0, foot_right.y - 1.0, 8.0, 3.5), Color("#171c27"))
    draw_rect(Rect2(foot_left.x - 3.0, foot_left.y, 5.0, 1.0), Color("#9ba5b2"))
    draw_rect(Rect2(foot_right.x - 3.0, foot_right.y, 5.0, 1.0), Color("#9ba5b2"))

    # Brazo posterior, dibujado antes del torso para dar profundidad.
    var back_shoulder := p + Vector2(-side * 7.0, -10.0)
    var back_elbow := p + Vector2(-side * 11.0, -3.0 + walk * 0.4)
    var back_hand := p + Vector2(-side * 9.0, 2.0 + walk * 0.5)
    _draw_limb(back_shoulder, back_elbow, 4.8, dark_color, main_color)
    _draw_limb(back_elbow, back_hand, 4.0, skin_shadow, skin)

    # Torso con hombros, cintura, sombreado y detalles propios de cada ropa.
    var torso_width := 19.0
    if character_id == 1:
        torso_width = 22.0
    elif character_id == 2:
        torso_width = 17.0
    draw_rect(Rect2(p.x - torso_width * 0.5, p.y - 14.0, torso_width, 20.0), Color("#20232e"))
    draw_rect(Rect2(p.x - torso_width * 0.5 + 1.0, p.y - 13.0, torso_width - 2.0, 17.0), main_color)
    draw_rect(Rect2(p.x - torso_width * 0.5 + 2.0, p.y - 12.0, 3.0, 14.0), light_color)
    draw_rect(Rect2(p.x + torso_width * 0.5 - 4.0, p.y - 11.0, 2.0, 13.0), dark_color)
    draw_rect(Rect2(p.x - 7.0, p.y + 3.0, 14.0, 3.0), dark_color)
    if character_id == 0:
        # Polo roja de Alex con cuello y pequeña abertura.
        draw_colored_polygon(PackedVector2Array([p + Vector2(-4, -13), p + Vector2(0, -9), p + Vector2(4, -13), p + Vector2(2, -7), p + Vector2(-2, -7)]), Color("#e9d7c0"))
        draw_line(p + Vector2(0, -7), p + Vector2(0, 1), Color("#7f2830"), 1.0)
    elif character_id == 1:
        # Camisa azul de Memo, mas ancha, con botones y cuello.
        draw_colored_polygon(PackedVector2Array([p + Vector2(-5, -13), p + Vector2(0, -9), p + Vector2(5, -13), p + Vector2(3, -7), p + Vector2(-3, -7)]), Color("#d8e3ef"))
        draw_line(p + Vector2(0, -7), p + Vector2(0, 3), Color("#d8e3ef"), 1.0)
        draw_circle(p + Vector2(0, -2), 0.7, Color("#f4e5c8"))
    else:
        # Sudadera gris de Robert con bolsillo frontal.
        draw_rect(Rect2(p.x - 5.0, p.y - 3.0, 10.0, 4.0), dark_color, false, 1.0)
        draw_line(p + Vector2(-5, -12), p + Vector2(0, -8), light_color, 1.0)
        draw_line(p + Vector2(5, -12), p + Vector2(0, -8), light_color, 1.0)

    # Cuello y brazo delantero; el puño se proyecta hacia donde mira el jugador.
    draw_rect(Rect2(p.x - 3.0, p.y - 18.0, 6.0, 6.0), skin_shadow)
    var front_shoulder := p + Vector2(side * 7.0, -10.0)
    var front_elbow := p + Vector2(side * (10.0 if not attacking else 13.0), -4.0)
    var front_hand := p + Vector2(side * (9.0 if not attacking else 22.0), 1.0)
    if attacking:
        front_elbow = p + Vector2(side * 13.0, -8.0)
        front_hand = p + Vector2(side * 23.0, -8.0)
    _draw_limb(front_shoulder, front_elbow, 5.2, main_color, light_color)
    _draw_limb(front_elbow, front_hand, 4.2, skin_shadow, skin)
    draw_circle(front_hand, 2.5, skin)

    # Cabeza, cabello y rostro.
    draw_rect(Rect2(p.x - 8.0, p.y - 29.0, 16.0, 15.0), Color("#20232e"))
    draw_rect(Rect2(p.x - 7.0, p.y - 28.0, 14.0, 13.0), skin)
    draw_rect(Rect2(p.x - 7.0, p.y - 29.0, 14.0, 4.0), Color("#30251f"))
    draw_rect(Rect2(p.x - 8.0, p.y - 26.0, 3.0, 5.0), Color("#30251f"))
    draw_rect(Rect2(p.x + 5.0, p.y - 26.0, 3.0, 5.0), Color("#30251f"))
    draw_rect(Rect2(p.x - 6.0, p.y - 22.0, 3.0, 2.0), Color("#29232c"))
    draw_rect(Rect2(p.x + 3.0, p.y - 22.0, 3.0, 2.0), Color("#29232c"))
    draw_rect(Rect2(p.x - 2.0, p.y - 18.0, 4.0, 1.0), Color("#9c5e52"))
    if character_id == 0:
        # Lentes y barba corta de Alex.
        draw_rect(Rect2(p.x - 7.0, p.y - 23.0, 6.0, 4.0), Color("#1d2634"), false, 1.0)
        draw_rect(Rect2(p.x + 1.0, p.y - 23.0, 6.0, 4.0), Color("#1d2634"), false, 1.0)
        draw_line(p + Vector2(-1, -21), p + Vector2(1, -21), Color("#1d2634"), 1.0)
        draw_rect(Rect2(p.x - 3.0, p.y - 17.0, 6.0, 2.0), Color("#352a28"))
    elif character_id == 1:
        # Lentes de Memo.
        draw_rect(Rect2(p.x - 7.0, p.y - 23.0, 6.0, 4.0), Color("#d4e1e9"), false, 1.0)
        draw_rect(Rect2(p.x + 1.0, p.y - 23.0, 6.0, 4.0), Color("#d4e1e9"), false, 1.0)
        draw_line(p + Vector2(-1, -21), p + Vector2(1, -21), Color("#d4e1e9"), 1.0)
    else:
        # Gorra blanca característica de Robert.
        draw_rect(Rect2(p.x - 9.0, p.y - 31.0, 18.0, 5.0), Color("#f1f1e8"))
        draw_rect(Rect2(p.x - 5.0, p.y - 33.0, 11.0, 3.0), Color("#ffffff"))
        draw_rect(Rect2(p.x + 5.0, p.y - 27.0, 5.0, 2.0), Color("#d7d9dc"))

    _text("P%d %s" % [player_index + 1, NAMES[character_id]], Vector2(p.x - 18, p.y - 39), 6, Color("#fff5dc"))
    if attacking:
        var hit_start := p + Vector2(side * 22.0, -8.0)
        var hit_end := p + Vector2(side * 31.0, -8.0)
        draw_line(hit_start, hit_end, Color("#fff08a"), 3.0)
        draw_line(hit_start + Vector2(0, -3), hit_end + Vector2(0, -3), Color.WHITE, 1.0)
        draw_line(hit_end, hit_end + Vector2(side * 4.0, -5.0), Color("#ffe18a"), 1.0)

func _draw_enemy(pos: Vector2, hp: int, maximum: int, is_boss: bool = false, enemy_type: int = 0, attack_state: int = 0, facing: float = -1.0) -> void:
    if is_boss:
        # Jefe final: silueta mas alta y ancha, con armadura y detalles dorados.
        draw_rect(Rect2(pos.x - 18, pos.y - 23, 36, 39), Color("#211e2b"))
        draw_rect(Rect2(pos.x - 16, pos.y - 21, 32, 33), Color("#71313e"))
        draw_rect(Rect2(pos.x - 14, pos.y - 19, 7, 27), Color("#b64c55"))
        draw_rect(Rect2(pos.x + 9, pos.y - 18, 5, 25), Color("#4b2938"))
        draw_rect(Rect2(pos.x - 20, pos.y - 18, 7, 17), Color("#d0a34e"))
        draw_rect(Rect2(pos.x + 13, pos.y - 18, 7, 17), Color("#d0a34e"))
        draw_rect(Rect2(pos.x - 15, pos.y + 10, 12, 14), Color("#293347"))
        draw_rect(Rect2(pos.x + 3, pos.y + 10, 12, 14), Color("#293347"))
        draw_rect(Rect2(pos.x - 18, pos.y + 22, 14, 4), Color("#171c27"))
        draw_rect(Rect2(pos.x + 3, pos.y + 22, 15, 4), Color("#171c27"))
        draw_rect(Rect2(pos.x - 11, pos.y - 39, 22, 17), Color("#d9a47e"))
        draw_rect(Rect2(pos.x - 13, pos.y - 42, 26, 7), Color("#29232c"))
        draw_rect(Rect2(pos.x - 8, pos.y - 34, 4, 3), Color("#29232c"))
        draw_rect(Rect2(pos.x + 4, pos.y - 34, 4, 3), Color("#29232c"))
        draw_rect(Rect2(pos.x - 5, pos.y - 27, 10, 3), Color("#70443f"))
        draw_rect(Rect2(pos.x - 10, pos.y - 14, 20, 5), Color("#e0b95e"))
        draw_rect(Rect2(pos.x - 7, pos.y - 7, 14, 3), Color("#e0b95e"))
        draw_rect(Rect2(pos.x - 27, pos.y - 52, 54, 6), Color("#241d2b"))
        draw_rect(Rect2(pos.x - 26, pos.y - 51, 52.0 * float(hp) / float(maximum), 4), Color("#ed454d"))
        draw_rect(Rect2(pos.x - 27, pos.y - 52, 54, 6), Color("#ffe0a0"), false, 1.0)
        # Bate visible: levantado durante la preparacion y extendido al golpear.
        var bat_start := pos + Vector2(facing * 13.0, -12.0 if attack_state == 1 else -7.0)
        var bat_end := pos + Vector2(facing * (43.0 if attack_state == 2 else 27.0), -9.0 if attack_state == 2 else -30.0)
        draw_line(bat_start, bat_end, Color("#3b241b"), 4.0)
        draw_line(bat_start + Vector2(0, -1), bat_end + Vector2(0, -1), Color("#b47a43"), 2.0)
        draw_rect(Rect2(bat_end.x - 3.0, bat_end.y - 4.0, 6.0, 8.0), Color("#d4b16b"))
        if attack_state == 1:
            draw_arc(pos + Vector2(facing * 22.0, -17.0), 12.0, -1.2, 0.3, 10, Color("#ffe18a"), 1.5)
        elif attack_state == 2:
            draw_line(pos + Vector2(facing * 17.0, -28.0), pos + Vector2(facing * 48.0, -7.0), Color("#fff0a0"), 3.0)
        return

    # Enemigos antropomorfos: cabeza, torso, brazos articulados y piernas.
    var skin := Color("#c98f70")
    var skin_light := Color("#e0ad88")
    var shirt := Color("#a84450")
    var shirt_dark := Color("#713b49")
    var pants := Color("#293347")
    var hair := Color("#29232c")
    var body_width := 18.0
    var body_height := 17.0
    var head_width := 14.0
    var head_height := 13.0
    var arm_thickness := 4.2
    var leg_thickness := 4.5
    var walk := sin(elapsed * 8.0 + pos.x * 0.07) * 1.5

    if enemy_type == 1:
        # Rival agil: sudadera verde, cuerpo delgado y zapatillas claras.
        shirt = Color("#397b57")
        shirt_dark = Color("#24513d")
        pants = Color("#34394c")
        hair = Color("#24232d")
        body_width = 16.0
        arm_thickness = 3.8
        leg_thickness = 4.0
    elif enemy_type == 2:
        # Grandote: chaleco oscuro, hombros anchos y brazos robustos.
        shirt = Color("#79533b")
        shirt_dark = Color("#49372f")
        pants = Color("#3b4051")
        hair = Color("#211e2b")
        body_width = 23.0
        body_height = 19.0
        head_width = 15.0
        arm_thickness = 5.5
        leg_thickness = 5.2

    var hip_l := pos + Vector2(-4.0, 4.0)
    var hip_r := pos + Vector2(4.0, 4.0)
    var knee_l := pos + Vector2(-5.0 + walk, 10.0)
    var knee_r := pos + Vector2(5.0 - walk, 10.0)
    var foot_l := pos + Vector2(-7.0 + walk, 16.0)
    var foot_r := pos + Vector2(7.0 - walk, 16.0)
    _draw_limb(hip_l, knee_l, leg_thickness, pants.darkened(0.08), pants.lightened(0.12))
    _draw_limb(knee_l, foot_l, leg_thickness - 0.5, pants, pants.darkened(0.08))
    _draw_limb(hip_r, knee_r, leg_thickness, pants, pants.lightened(0.12))
    _draw_limb(knee_r, foot_r, leg_thickness - 0.5, pants.darkened(0.05), pants)
    draw_rect(Rect2(foot_l.x - 4.0, foot_l.y - 1.0, 8.0, 3.0), Color("#171c27"))
    draw_rect(Rect2(foot_r.x - 4.0, foot_r.y - 1.0, 8.0, 3.0), Color("#171c27"))
    if enemy_type == 1:
        draw_rect(Rect2(foot_l.x - 3.0, foot_l.y, 6.0, 1.0), Color("#d6d7c9"))
        draw_rect(Rect2(foot_r.x - 3.0, foot_r.y, 6.0, 1.0), Color("#d6d7c9"))

    # Brazos traseros y delanteros, con codos y puños visibles.
    var shoulder_l := pos + Vector2(-body_width * 0.5, -10.0)
    var elbow_l := pos + Vector2(-body_width * 0.5 - 4.0, -3.0 + walk * 0.4)
    var hand_l := pos + Vector2(-body_width * 0.5 - 3.0, 2.0 + walk * 0.4)
    _draw_limb(shoulder_l, elbow_l, arm_thickness, shirt_dark, shirt)
    _draw_limb(elbow_l, hand_l, arm_thickness - 0.8, skin, skin_light)
    var shoulder_r := pos + Vector2(body_width * 0.5, -10.0)
    var elbow_r := pos + Vector2(body_width * 0.5 + 4.0, -4.0 - walk * 0.4)
    var hand_r := pos + Vector2(body_width * 0.5 + 3.0, 2.0 - walk * 0.4)
    _draw_limb(shoulder_r, elbow_r, arm_thickness, shirt, shirt_dark)
    _draw_limb(elbow_r, hand_r, arm_thickness - 0.8, skin, skin_light)
    draw_circle(hand_l, 2.1, skin_light)
    draw_circle(hand_r, 2.1, skin_light)

    # Torso con volumen, cuello y detalles distintos por arquetipo.
    draw_rect(Rect2(pos.x - body_width * 0.5 - 1.0, pos.y - 16.0, body_width + 2.0, body_height), Color("#211e2b"))
    draw_rect(Rect2(pos.x - body_width * 0.5, pos.y - 15.0, body_width, body_height - 2.0), shirt)
    draw_rect(Rect2(pos.x - body_width * 0.5 + 2.0, pos.y - 14.0, 3.0, body_height - 5.0), shirt.lightened(0.2))
    draw_rect(Rect2(pos.x + body_width * 0.5 - 4.0, pos.y - 13.0, 2.0, body_height - 6.0), shirt_dark)
    if enemy_type == 0:
        # Pañuelo rojo y chaqueta abierta del pandillero comun.
        draw_colored_polygon(PackedVector2Array([pos + Vector2(-4, -15), pos + Vector2(0, -10), pos + Vector2(4, -15), pos + Vector2(2, -7), pos + Vector2(-2, -7)]), Color("#e5d2b6"))
        draw_line(pos + Vector2(0, -7), pos + Vector2(0, 1), Color("#4b2938"), 1.0)
    elif enemy_type == 1:
        # Cierre y capucha del rival veloz.
        draw_line(pos + Vector2(0, -14), pos + Vector2(0, 2), Color("#d2dfc8"), 1.0)
        draw_arc(pos + Vector2(0, -16), 8.0, PI, TAU, 12, shirt_dark, 2.0)
    else:
        # Chaleco acolchado del grandote.
        draw_rect(Rect2(pos.x - 4.0, pos.y - 13.0, 8.0, 13.0), shirt_dark)
        draw_rect(Rect2(pos.x - 2.0, pos.y - 12.0, 4.0, 10.0), Color("#c49a55"))

    draw_rect(Rect2(pos.x - 2.5, pos.y - 20.0, 5.0, 5.0), skin.darkened(0.12))
    draw_rect(Rect2(pos.x - head_width * 0.5, pos.y - 31.0, head_width, head_height + 1.0), Color("#211e2b"))
    draw_rect(Rect2(pos.x - head_width * 0.5 + 1.0, pos.y - 30.0, head_width - 2.0, head_height - 1.0), skin)
    draw_rect(Rect2(pos.x - head_width * 0.5, pos.y - 31.0, head_width, 4.0), hair)
    draw_rect(Rect2(pos.x - head_width * 0.5, pos.y - 28.0, 3.0, 5.0), hair)
    draw_rect(Rect2(pos.x + head_width * 0.5 - 3.0, pos.y - 28.0, 3.0, 5.0), hair)
    draw_rect(Rect2(pos.x - 4.5, pos.y - 23.0, 2.0, 2.0), Color("#29232c"))
    draw_rect(Rect2(pos.x + 2.5, pos.y - 23.0, 2.0, 2.0), Color("#29232c"))
    draw_line(pos + Vector2(-2.0, -19.0), pos + Vector2(2.0, -19.0), Color("#70443f"), 1.0)
    if enemy_type == 1:
        draw_rect(Rect2(pos.x - 8.0, pos.y - 33.0, 16.0, 4.0), Color("#397b57"))
        draw_rect(Rect2(pos.x + 2.0, pos.y - 29.0, 7.0, 2.0), Color("#24513d"))
    elif enemy_type == 2:
        draw_rect(Rect2(pos.x - 8.0, pos.y - 18.0, 16.0, 3.0), Color("#49372f"))
        draw_rect(Rect2(pos.x - 5.0, pos.y - 24.0, 10.0, 2.0), Color("#211e2b"))

    if attack_state == 1:
        # Preparacion legible: el enemigo recoge el brazo y muestra el puno elevado.
        var wind_shoulder := pos + Vector2(facing * 7.0, -13.0)
        var wind_elbow := pos + Vector2(facing * 13.0, -23.0)
        var wind_fist := pos + Vector2(facing * 17.0, -27.0)
        draw_line(wind_shoulder, wind_elbow, shirt_dark, 5.0)
        draw_line(wind_elbow, wind_fist, skin, 4.0)
        draw_rect(Rect2(wind_fist.x - 2.5, wind_fist.y - 2.5, 5.0, 5.0), skin_light)
        draw_arc(pos + Vector2(facing * 17.0, -25.0), 8.0, -0.8 if facing > 0 else PI - 0.8, 0.8 if facing > 0 else PI + 0.8, 8, Color("#ffe18a"), 1.5)
    elif attack_state == 2:
        # Golpe extendido durante la ventana activa: brazo y puno sobresalen del torso.
        var swing_shoulder := pos + Vector2(facing * 7.0, -13.0)
        var swing_elbow := pos + Vector2(facing * 18.0, -12.0)
        var swing_fist := pos + Vector2(facing * 29.0, -10.0)
        draw_line(swing_shoulder, swing_elbow, shirt_dark, 5.0)
        draw_line(swing_elbow, swing_fist, skin_light, 4.5)
        draw_rect(Rect2(swing_fist.x - 3.0, swing_fist.y - 3.0, 6.0, 6.0), Color("#f0bd91"))
        draw_line(swing_fist + Vector2(facing * 2.0, -4.0), swing_fist + Vector2(facing * 8.0, -7.0), Color("#fff0a0"), 2.0)
    _draw_health_bar(pos + Vector2(-12, -37), hp, maximum, Color("#ff6969"))

func _set_draw_transform(offset: Vector2) -> void:
    # Conserva el desplazamiento de camara o el centrado de la interfaz.
    _active_draw_offset = offset
    draw_set_transform(offset, 0.0, Vector2.ONE)

func _text(value: String, at: Vector2, size: int, color: Color) -> void:
    # El mundo conserva sus coordenadas logicas, pero el texto se compone
    # con un tamano de fuente equivalente a pixeles Full HD antes de
    # regresar a la transformacion normal de dibujo. Esto evita ampliar
    # glifos diminutos ya rasterizados.
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / TEXT_RENDER_SCALE)
    var native_position := (at + _active_draw_offset) * TEXT_RENDER_SCALE
    var native_size := maxi(1, roundi(float(size) * TEXT_RENDER_SCALE))
    draw_string(FONT, native_position, value, HORIZONTAL_ALIGNMENT_LEFT, -1, native_size, color)
    draw_set_transform(_active_draw_offset, 0.0, Vector2.ONE)
