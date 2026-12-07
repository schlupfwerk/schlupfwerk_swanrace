class_name HardwareTier
extends RefCounted
## Picks a graphics preset for this device from its GPU, memory and CPU. Used on
## the first run only (no settings saved yet) and by "Restore defaults": once the
## player changes the quality, their choice wins.
##
## Phones always start on ULTRA_LOW (the owner's call, 2026-12-07: smooth
## first, the player can raise it); what their GPU fits is still worked out,
## for the log and for old saves. Phones stop at MEDIUM: even a Galaxy S23
## runs the busiest maps at 40-70 FPS on it. Weak phone GPUs get ULTRA_LOW, which also switches to the OpenGL
## renderer: a Realme C65 (Mali-G52 MC2) stayed under 15 FPS on LOW with Vulkan.
## Only strong desktop GPUs get ULTRA.

const GB := 1024 * 1024 * 1024
## Memory as the system reports it: a bit under the nominal size (16 GB shows
## as about 15.7).
const RAM_4 := 3.5 * GB
const RAM_6 := 5.5 * GB
const RAM_8 := 7.5 * GB
const RAM_16 := 15.0 * GB

## Desktop GPUs strong enough for ULTRA (render scale 1.5, TAA).
const ULTRA_GPUS := [
	"RTX 207", "RTX 208", "RTX 307", "RTX 308", "RTX 309", "RTX 4060 TI", "RTX 407", "RTX 408",
	"RTX 409", "RTX 5060 TI", "RTX 507", "RTX 508", "RTX 509", "RX 68", "RX 69", "RX 77", "RX 78", "RX 79", "RX 907", "ARC(TM) B5",
	"ARC(TM) B7", "ARC B5", "ARC B7", "ARC(TM) A77", "ARC A77",
]
## Laptop GPUs strong enough for ULTRA (the others get HIGH).
const ULTRA_LAPTOP_GPUS := ["RTX 308", "RTX 408", "RTX 409", "RTX 508", "RTX 509"]
## Software renderers and remote desktops: as light as possible.
const SOFTWARE_GPUS := ["LLVMPIPE", "SWIFTSHADER", "MICROSOFT BASIC", "SOFTPIPE", "VIRTUAL"]
## Steam Deck APU (Van Gogh): MEDIUM fits its 800p screen.
const STEAM_DECK_GPUS := ["CUSTOM GPU 0405", "VAN GOGH", "SEPHIROTH"]
## Integrated GPUs good enough for MEDIUM on a PC (the rest get LOW).
const GOOD_INTEGRATED := ["RADEON 680M", "RADEON 760M", "RADEON 780M", "RADEON 880M",
	"RADEON 890M", "RADEON 8060S", "ARC(TM) GRAPHICS", "ARC GRAPHICS", "IRIS(R) XE", "IRIS XE"]


## The preset to start with (`quality`), the one this device fits (`fits`) and
## the reason (for the log).
static func detect() -> Dictionary:
	var gpu := RenderingServer.get_video_adapter_name().to_upper()
	var kind := RenderingServer.get_video_adapter_type()
	var memory: int = OS.get_memory_info().get("physical", -1)
	var cores := OS.get_processor_count()
	var fits: Settings.Quality
	if OS.has_feature("mobile"):
		fits = _phone(gpu, memory, cores)
	else:
		fits = _desktop(gpu, kind, memory, cores)
	# The emulator already runs on OpenGL and keeps what it fits.
	var phone := OS.has_feature("mobile") and not OS.has_feature("emulator")
	var quality := Settings.Quality.ULTRA_LOW if phone else fits
	var reason := "%s (type %d), %.1f GB, %d cores" % [
		RenderingServer.get_video_adapter_name(), kind, memory / float(GB), cores]
	return {"quality": quality, "fits": fits, "reason": reason}


static func _desktop(gpu: String, kind: int, memory: int, cores: int) -> Settings.Quality:
	if _has_any(gpu, SOFTWARE_GPUS) or kind == RenderingDevice.DEVICE_TYPE_CPU:
		return Settings.Quality.LOW
	if _has_any(gpu, STEAM_DECK_GPUS):
		return Settings.Quality.MEDIUM
	var low_memory := memory > 0 and memory < RAM_8
	# Apple silicon (M1 and later): integrated, but strong.
	if gpu.begins_with("APPLE M"):
		return Settings.Quality.MEDIUM if low_memory else Settings.Quality.HIGH
	if kind == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
		if low_memory or cores < 4:
			return Settings.Quality.MEDIUM
		if _has_any(gpu, ULTRA_GPUS) and memory >= RAM_16 and cores >= 8:
			if not gpu.contains("LAPTOP") or _has_any(gpu, ULTRA_LAPTOP_GPUS):
				return Settings.Quality.ULTRA
		return Settings.Quality.HIGH
	# Integrated (or unknown, e.g. the OpenGL renderer does not tell).
	if low_memory or cores < 4:
		return Settings.Quality.LOW
	if _has_any(gpu, GOOD_INTEGRATED) or kind == RenderingDevice.DEVICE_TYPE_OTHER:
		return Settings.Quality.MEDIUM
	return Settings.Quality.LOW


static func _phone(gpu: String, memory: int, cores: int) -> Settings.Quality:
	# The emulator already runs on OpenGL.
	if OS.has_feature("emulator"):
		return Settings.Quality.LOW
	if (memory > 0 and memory < RAM_4) or cores < 6:
		return Settings.Quality.ULTRA_LOW
	var number := _number_after(gpu, "ADRENO")
	if number > 0:
		# Adreno 640 (Snapdragon 855, 2019) and the 7xx line and newer. Under
		# 615: the 610/612 of cheap phones and the old 5xx/4xx lines.
		if number >= 640:
			return Settings.Quality.MEDIUM
		return Settings.Quality.LOW if number >= 615 else Settings.Quality.ULTRA_LOW
	if gpu.contains("IMMORTALIS"):
		return Settings.Quality.MEDIUM
	number = _number_after(gpu, "MALI-G")
	if number > 0:
		# Mali-G76 and up, and the newer G610/G710/G615/G715... line. G57 and
		# G68 get LOW; the older and smaller ones (G31, G51, G52, G71, G72)
		# ULTRA_LOW.
		if number >= 76:
			return Settings.Quality.MEDIUM
		return Settings.Quality.LOW if number in [57, 68] else Settings.Quality.ULTRA_LOW
	if gpu.contains("POWERVR"):
		# PowerVR GE8320 and the like (Helio A22, G35): the weakest of all.
		return Settings.Quality.ULTRA_LOW
	# Apple GPUs (iPhone, iPad) and anything unknown: by memory.
	return Settings.Quality.MEDIUM if memory < 0 or memory >= RAM_6 else Settings.Quality.LOW


static func _has_any(text: String, words: Array) -> bool:
	for word in words:
		if text.contains(word):
			return true
	return false


## The number right after `word` ("ADRENO (TM) 740" -> 740), or 0.
static func _number_after(text: String, word: String) -> int:
	var at := text.find(word)
	if at < 0:
		return 0
	var digits := ""
	for c in text.substr(at + word.length()):
		if c >= "0" and c <= "9":
			digits += c
		elif digits != "":
			break
	return int(digits)
