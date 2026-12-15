extends Node
## Short original sounds, cached once. No network, music loop or external audio.
var _bank := {}
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}
var _age := 0.0

func _ready() -> void:
	if DisplayServer.get_name() == "headless": return
	for i in 5:
		var player := AudioStreamPlayer.new()
		player.volume_db = -9
		add_child(player)
		_voices.append(player)
	_bank.flick = _note([460,920],0.075,0.14)
	_bank.bump = _note([192,540],0.080,0.36)
	_bank.tag = _note([790,420,205],0.095,0.12)
	_bank.title = _note([392,494,587,784],0.105,0.025)
	_bank.flag = _note([880,1175],0.065,0.025)
	_bank.fall = _note([310,232,155],0.09,0.04)

func _note(freqs: Array, length: float, rough: float) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	var rate := 22050
	var n := int(rate*length)
	var rng := RandomNumberGenerator.new()
	rng.seed = 913
	bytes.resize(n*freqs.size()*2)
	for j in freqs.size():
		for i in n:
			var t := float(i)/rate
			var a: float = TAU*t*freqs[j]
			var envelope := minf(1.0,t*500.0) * exp(-5.0*t/length)
			var sample := (0.63*sin(a)+0.16*sin(a*2.03)+rough*rng.randf_range(-1,1))*envelope
			bytes.encode_s16(2*(j*n+i),clampi(roundi(sample*28000),-32767,32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = bytes
	return stream

func _process(delta: float) -> void:
	_age += delta

func play(cue: String, pitch := 1.0) -> void:
	if _voices.is_empty() or _age - _last.get(cue,-1.0) < 0.11: return
	_last[cue] = _age
	var player := _voices[_next]
	_next = (_next+1)%_voices.size()
	player.stream = _bank[cue]
	player.pitch_scale = pitch
	player.play()
