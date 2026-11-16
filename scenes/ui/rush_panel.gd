extends PanelContainer

const Formatter = preload("res://scripts/number_formatter.gd")

@onready var rush_button: Button = $RushContent/RushButton
@onready var rush_gradient: TextureRect = $RushContent/RushButton/RushGradient
@onready var heat_label: Label = $RushContent/HeatRow/HeatLabel
@onready var heat_bar: ProgressBar = $RushContent/HeatRow/HeatBar
@onready var overheated_label: Label = $RushContent/OverheatedLabel
@onready var rush_upgrade_button: Button = $RushContent/UpgradeButtons/RushUpgradeButton
@onready var cooling_upgrade_button: Button = $RushContent/UpgradeButtons/CoolingUpgradeButton

var _heat_fill: StyleBoxFlat
var _last_heat_percent: int = -1
var _last_heat_value: float = -1.0


func _ready() -> void:
	rush_gradient.texture = _create_pill_texture()
	rush_button.pressed.connect(_on_rush_pressed)
	rush_upgrade_button.pressed.connect(_on_rush_upgrade_pressed)
	cooling_upgrade_button.pressed.connect(_on_cooling_upgrade_pressed)
	GameState.coins_changed.connect(_refresh_upgrades)
	_heat_fill = heat_bar.get_theme_stylebox("fill").duplicate() as StyleBoxFlat
	heat_bar.add_theme_stylebox_override("fill", _heat_fill)
	_refresh_upgrades(GameState.coins)
	_refresh_heat()


func _create_pill_texture() -> Texture2D:
	# Generate a tiny rounded gradient once, avoiding an imported asset dependency.
	const WIDTH: int = 640
	const HEIGHT: int = 120
	var image: Image = Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
	var top: Color = Color("#ff789a")
	var middle: Color = Color("#f45476")
	var bottom: Color = Color("#e94560")
	for y in range(HEIGHT):
		var fraction: float = float(y) / float(HEIGHT - 1)
		var row_color: Color = top.lerp(middle, fraction * 2.0) if fraction < 0.5 else middle.lerp(bottom, (fraction - 0.5) * 2.0)
		for x in range(WIDTH):
			var cap_x: float = clampf(float(x), 60.0, float(WIDTH) - 60.0)
			var dx: float = float(x) - cap_x
			var dy: float = float(y) - float(HEIGHT) * 0.5
			row_color.a = clampf(58.5 - sqrt(dx * dx + dy * dy), 0.0, 1.0)
			image.set_pixel(x, y, row_color)
	return ImageTexture.create_from_image(image)


func _process(_delta: float) -> void:
	_refresh_heat()


func _refresh_heat() -> void:
	var heat: float = GameState.heat
	heat_bar.value = heat
	var heat_percent: int = roundi(heat)
	if heat_percent != _last_heat_percent:
		_last_heat_percent = heat_percent
		heat_label.text = "HEAT %d%%" % heat_percent
	rush_button.disabled = GameState.is_overheated
	rush_gradient.modulate = Color(1, 1, 1, 0.4 if GameState.is_overheated else 1.0)
	overheated_label.visible = GameState.is_overheated
	# Interpolate continuously through green, yellow, and red as heat changes.
	if absf(heat - _last_heat_value) < 0.05:
		return
	_last_heat_value = heat
	var fraction: float = clampf(heat / 100.0, 0.0, 1.0)
	if fraction < 0.5:
		_heat_fill.bg_color = Color("#4caf50").lerp(Color("#f5c518"), fraction * 2.0)
	else:
		_heat_fill.bg_color = Color("#f5c518").lerp(Color("#e94560"), (fraction - 0.5) * 2.0)


func _refresh_upgrades(_coins: float) -> void:
	var rush_cost: float = EconomyManager.get_rush_upgrade_cost()
	var cooling_cost: float = EconomyManager.get_cooling_upgrade_cost()
	rush_upgrade_button.text = "Upgrade Rush (%s)" % Formatter.format(rush_cost)
	cooling_upgrade_button.text = "Upgrade Cooling (%s)" % Formatter.format(cooling_cost)
	rush_upgrade_button.disabled = GameState.coins < rush_cost
	cooling_upgrade_button.disabled = GameState.coins < cooling_cost


func _on_rush_pressed() -> void:
	var coins_before: float = GameState.coins
	EconomyManager.do_rush()
	var gained: float = GameState.coins - coins_before
	if gained > 0.0:
		PopupManager.spawn_popup("+%s Coins" % Formatter.format(gained), rush_button.get_global_rect().get_center(), Color("#4caf50"))
	_refresh_heat()


func _on_rush_upgrade_pressed() -> void:
	EconomyManager.upgrade_rush()
	_refresh_upgrades(GameState.coins)


func _on_cooling_upgrade_pressed() -> void:
	EconomyManager.upgrade_cooling()
	_refresh_upgrades(GameState.coins)
