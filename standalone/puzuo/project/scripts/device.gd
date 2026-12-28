extends RefCounted
## Device profile and layout mode. Every platform question is answered here so the
## lesson, the gesture layer and the drawing never test the OS themselves.
## Sizes in the drawing are designed in millimetres and multiplied by px_per_mm.
enum Profile { DESKTOP, TABLET, PHONE }

## A handheld screen whose short edge is below this many millimetres uses the phone
## layout. Phones stop near 75 mm and small tablets start near 105 mm (an 8-inch
## 16:10 panel is about 108 mm), so the line is drawn between the two.
const PHONE_SHORT_EDGE_MM := 100.0
## Used when the platform reports no usable density.
const FALLBACK_DPI := 160.0
## Handheld screens report densities that keep this figure plausible.
const SANITY_MM := Vector2(40.0, 900.0)

var profile: int = Profile.DESKTOP
var touch := false          # raw touch events are translated into gestures
var px_per_mm := 3.0        # logical canvas units per physical millimetre
var safe := Rect2()         # area clear of cut-outs, rounded corners and system gestures
var short_edge_mm := 0.0
var long_edge_mm := 0.0
var forced := ""            # "desktop" | "tablet" | "phone", for tests only
var forced_dpi := 0         # reported density override, for tests only
var density_known := true

func _init() -> void:
	forced = _arg("--puzuo-profile=")
	if forced.is_empty():
		forced = OS.get_environment("PUZUO_PROFILE").to_lower()
	var d = _arg("--puzuo-dpi=")
	if d.is_empty():
		d = OS.get_environment("PUZUO_DPI")
	forced_dpi = int(d) if d.is_valid_int() else 0

func _arg(prefix:String) -> String:
	# Engine arguments come before "--", user arguments after it; accept either.
	for a in OS.get_cmdline_args():
		if a.begins_with(prefix):
			return a.trim_prefix(prefix).to_lower()
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.trim_prefix(prefix).to_lower()
	return ""

func handheld() -> bool:
	return profile!=Profile.DESKTOP

## Call once the control is inside the tree, and again whenever the window changes.
func detect(control:Control) -> void:
	var win=control.get_window()
	var screen=win.current_screen if win else DisplayServer.get_primary_screen()
	var px=Vector2(DisplayServer.screen_get_size(screen))
	var dpi=float(forced_dpi) if forced_dpi>0 else float(DisplayServer.screen_get_dpi(screen))
	density_known=dpi>=20.0 and px.x>0 and px.y>0
	if not density_known:
		dpi=FALLBACK_DPI
	var mm=px*25.4/dpi
	var scale=1.0
	if control.is_inside_tree():
		scale=control.get_viewport().get_final_transform().get_scale().x
	px_per_mm=(dpi/25.4)/maxf(scale,.001)
	var platform_touch=OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	touch=platform_touch or DisplayServer.is_touchscreen_available()
	short_edge_mm=minf(mm.x,mm.y)
	long_edge_mm=maxf(mm.x,mm.y)
	profile=Profile.PHONE if touch and short_edge_mm<PHONE_SHORT_EDGE_MM else (Profile.TABLET if touch else Profile.DESKTOP)
	# Tests may name a layout and a density so phone and tablet runs are reproducible on a desk.
	match forced:
		"desktop":
			profile=Profile.DESKTOP
			touch=false
		"tablet":
			profile=Profile.TABLET
			touch=true
		"phone":
			profile=Profile.PHONE
			touch=true
	safe=_safe_area(control,win)

## Physical millimetres to logical canvas units.
func mm(value:float) -> float:
	return value*px_per_mm

## The smallest size a finger can be expected to hit reliably.
func finger() -> float:
	return mm(8.0)

## Movement below this distance still counts as a tap.
func slop() -> float:
	return maxf(12.0,mm(3.0))

func _safe_area(control:Control,win:Window) -> Rect2:
	var r=DisplayServer.get_display_safe_area()
	var whole=Rect2(Vector2.ZERO,control.size)
	if not handheld():
		return whole
	var scale=control.get_viewport().get_final_transform().get_scale()
	var origin=Vector2(win.position) if win else Vector2.ZERO
	var local=Rect2((Vector2(r.position)-origin)/scale,Vector2(r.size)/scale)
	# A windowed test run or an odd report must never shrink the page.
	if local.size.x<1 or local.size.y<1:
		return whole
	return whole.intersection(local)
