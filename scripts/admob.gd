extends Node

signal rewarded_ready_changed(is_ready: bool)
signal rewarded_unavailable
signal message_requested(message: String)

# Google test units. Replace both with this app's AdMob units before release.
const BANNER_UNIT_ID: String = "ca-app-pub-3940256099942544/6300978111"
const REWARDED_UNIT_ID: String = "ca-app-pub-3940256099942544/5224354917"

@onready var _banner_space: Control = $"../Layout/BannerAdContainer"
@onready var _banner_background: ColorRect = $"../Layout/BannerAdContainer/Background"
@onready var _banner_label: Label = $"../Layout/BannerAdContainer/BannerLabel"

var _initialized: bool = false
var _native_available: bool = false
var _banner_view: AdView
var _rewarded_ad: RewardedAd
var _rewarded_loader: RewardedAdLoader
var _loading_rewarded: bool = false
var _showing_rewarded: bool = false
var _reward_earned: bool = false
var _pending_reward: Callable


func _ready() -> void:
	_banner_space.visible = false
	if OS.get_name() != "Android" or not Engine.has_singleton("PoingGodotAdMob") or not Engine.has_singleton("PoingGodotAdMobAdView") or not Engine.has_singleton("PoingGodotAdMobAdSize") or not Engine.has_singleton("PoingGodotAdMobRewardedAd"):
		push_warning("AdMob native plugin is unavailable; ads are disabled.")
		return
	_native_available = true

	var listener := OnInitializationCompleteListener.new()
	listener.on_initialization_complete = _on_initialized
	MobileAds.initialize(listener)
	get_tree().create_timer(10.0).timeout.connect(_on_initialization_timeout)


func _on_initialized(_status: InitializationStatus) -> void:
	if _initialized:
		return
	_initialized = true
	_load_banner()
	_load_rewarded()


func _on_initialization_timeout() -> void:
	if not _initialized:
		push_warning("AdMob initialization timed out; gameplay continues without ads.")
		_banner_space.visible = false
		rewarded_ready_changed.emit(false)
		message_requested.emit("No video available right now.")


func _load_banner() -> void:
	if not _initialized or _banner_view != null:
		return
	var size := AdSize.get_current_orientation_anchored_adaptive_banner_ad_size(AdSize.FULL_WIDTH)
	_banner_view = AdView.new(BANNER_UNIT_ID, size, AdPosition.BOTTOM)
	var listener := AdListener.new()
	listener.on_ad_loaded = _on_banner_loaded
	listener.on_ad_failed_to_load = _on_banner_failed
	_banner_view.ad_listener = listener
	_banner_space.visible = true
	_banner_background.visible = true
	_banner_label.visible = true
	_banner_view.load_ad(AdRequest.new())


func _on_banner_loaded() -> void:
	_banner_space.visible = true
	_banner_background.visible = false
	_banner_label.visible = false
	# The native ad overlays Godot; reserve its measured height in the VBox.
	var pixel_height: int = _banner_view.get_height_in_pixels()
	var window_height: int = DisplayServer.window_get_size().y
	if pixel_height > 0 and window_height > 0:
		var canvas_height: float = get_viewport().get_visible_rect().size.y
		_banner_space.custom_minimum_size.y = maxf(90.0, pixel_height * canvas_height / window_height)


func _on_banner_failed(error: LoadAdError) -> void:
	push_warning("AdMob banner failed to load: %s" % error.message)
	_banner_space.visible = false
	_destroy_banner()


func _destroy_banner() -> void:
	if _banner_view != null:
		_banner_view.destroy()
		_banner_view = null


func _load_rewarded() -> void:
	if not _initialized or _loading_rewarded or _rewarded_ad != null:
		return
	_loading_rewarded = true
	_rewarded_loader = RewardedAdLoader.new()
	var callback := RewardedAdLoadCallback.new()
	callback.on_ad_loaded = _on_rewarded_loaded
	callback.on_ad_failed_to_load = _on_rewarded_load_failed
	_rewarded_loader.load(REWARDED_UNIT_ID, AdRequest.new(), callback)


func _on_rewarded_loaded(ad: RewardedAd) -> void:
	_loading_rewarded = false
	_rewarded_ad = ad
	var callbacks := FullScreenContentCallback.new()
	callbacks.on_ad_dismissed_full_screen_content = _on_rewarded_dismissed
	callbacks.on_ad_failed_to_show_full_screen_content = _on_rewarded_show_failed
	_rewarded_ad.full_screen_content_callback = callbacks
	rewarded_ready_changed.emit(true)


func _on_rewarded_load_failed(error: LoadAdError) -> void:
	_loading_rewarded = false
	push_warning("AdMob rewarded ad failed to load: %s" % error.message)
	rewarded_ready_changed.emit(false)
	message_requested.emit("No video available right now.")


func is_rewarded_ready() -> bool:
	return _rewarded_ad != null and not _showing_rewarded


func is_native_available() -> bool:
	return _native_available


func is_showing_rewarded() -> bool:
	return _showing_rewarded


func show_rewarded(on_reward: Callable) -> bool:
	if not is_rewarded_ready() or not on_reward.is_valid():
		return false
	_pending_reward = on_reward
	_reward_earned = false
	_showing_rewarded = true
	rewarded_ready_changed.emit(false)
	var listener := OnUserEarnedRewardListener.new()
	listener.on_user_earned_reward = _on_reward_earned
	_rewarded_ad.show(listener)
	return true


func _on_reward_earned(_item: RewardedItem) -> void:
	if _reward_earned:
		return
	_reward_earned = true
	if _pending_reward.is_valid():
		_pending_reward.call()
	_pending_reward = Callable()


func _on_rewarded_dismissed() -> void:
	if not _reward_earned:
		message_requested.emit("Reward not granted — video not completed")
	_finish_rewarded()


func _on_rewarded_show_failed(error: AdError) -> void:
	push_warning("AdMob rewarded ad failed to show: %s" % error.message)
	_pending_reward = Callable()
	rewarded_unavailable.emit()
	message_requested.emit("No video available right now.")
	_finish_rewarded()


func _finish_rewarded() -> void:
	_showing_rewarded = false
	_pending_reward = Callable()
	if _rewarded_ad != null:
		_rewarded_ad.destroy()
		_rewarded_ad = null
	_load_rewarded()


func show_message(message: String) -> void:
	message_requested.emit(message)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and _initialized:
		if _banner_view == null:
			_load_banner()
		if _rewarded_ad == null:
			_load_rewarded()


func _exit_tree() -> void:
	_destroy_banner()
	if _rewarded_ad != null:
		_rewarded_ad.destroy()
		_rewarded_ad = null
