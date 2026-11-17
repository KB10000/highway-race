--!strict
-- Joins MP3 clips into one "sheet" MP3 (one Roblox upload per car) and prints where each
-- clip sits, for EngineBanks regions. Pure Lune, no ffmpeg: copies the MPEG audio frames,
-- drops ID3 tags and the Xing / Info header frame of every clip (or players would take the
-- first clip's length for the whole sheet), and puts ~0.3 s of silent frames between clips
-- so a looping PlaybackRegion never bleeds into its neighbour.
--
-- lune run tools/audio/sheet.luau <out.mp3> <key>=<clip.mp3> [<key>=<clip.mp3> ...]
-- Prints one line per clip: <key> <start> <stop>  (seconds, encoder delay trimmed off)

local fs = require("@lune/fs")
local process = require("@lune/process")

local BITRATES_V1 = { 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320 }
local BITRATES_V2 = { 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160 }
local RATES = { [3] = { 44100, 48000, 32000 }, [2] = { 22050, 24000, 16000 }, [0] = { 11025, 12000, 8000 } }
local TRIM = 0.05 -- seconds cut off each end of a region (encoder delay / padding)
local GAP_FRAMES = 12

type Frame = { header: string, bytes: string, samples: number, rate: number }

local function parse(data: string): { Frame }
	local pos = 1
	if string.sub(data, 1, 3) == "ID3" then
		local b = { string.byte(data, 7, 10) }
		pos = 11 + ((b[1] * 128 + b[2]) * 128 + b[3]) * 128 + b[4]
	end
	local frames: { Frame } = {}
	local n = #data
	while pos + 3 <= n do
		local b1, b2, b3 = string.byte(data, pos, pos + 2)
		if b1 ~= 0xFF or bit32.band(b2, 0xE0) ~= 0xE0 then
			pos += 1 -- resync (junk / trailing tag)
			continue
		end
		local version = bit32.rshift(bit32.band(b2, 0x18), 3) -- 3 = MPEG1, 2 = MPEG2, 0 = MPEG2.5
		local layer = bit32.rshift(bit32.band(b2, 0x06), 1) -- 1 = Layer III
		local brIndex = bit32.rshift(b3, 4)
		local srIndex = bit32.rshift(bit32.band(b3, 0x0C), 2)
		local padding = bit32.rshift(bit32.band(b3, 0x02), 1)
		if version == 1 or layer ~= 1 or brIndex == 0 or brIndex == 15 or srIndex == 3 then
			pos += 1
			continue
		end
		local mpeg1 = version == 3
		local bitrate = (if mpeg1 then BITRATES_V1 else BITRATES_V2)[brIndex] * 1000
		local rate = RATES[version][srIndex + 1]
		local length = math.floor((if mpeg1 then 144 else 72) * bitrate / rate) + padding
		if pos + length - 1 > n then
			break
		end
		local bytes = string.sub(data, pos, pos + length - 1)
		local isInfo = #frames == 0 and (string.find(bytes, "Xing", 1, true) or string.find(bytes, "Info", 1, true))
		if not isInfo then
			table.insert(frames, {
				header = string.sub(bytes, 1, 4),
				bytes = bytes,
				samples = if mpeg1 then 1152 else 576,
				rate = rate,
			})
		end
		pos += length
	end
	return frames
end

-- A silent frame: the clip's own header (padding bit cleared) with an all-zero body.
local function silence(frame: Frame): string
	local h = { string.byte(frame.header, 1, 4) }
	h[3] = bit32.band(h[3], 0xFD)
	local b3 = h[3]
	local mpeg1 = bit32.band(h[2], 0x18) == 0x18
	local version = bit32.rshift(bit32.band(h[2], 0x18), 3)
	local bitrate = (if mpeg1 then BITRATES_V1 else BITRATES_V2)[bit32.rshift(b3, 4)] * 1000
	local rate = RATES[version][bit32.rshift(bit32.band(b3, 0x0C), 2) + 1]
	local length = math.floor((if mpeg1 then 144 else 72) * bitrate / rate)
	return string.char(h[1], h[2], h[3], h[4]) .. string.rep("\0", length - 4)
end

local args = process.args
local out = args[1]
assert(out and #args >= 2, "usage: sheet.luau <out.mp3> <key>=<clip.mp3> ...")
local parts: { string } = {}
local time = 0
local rate: number? = nil
for i = 2, #args do
	local key, path = string.match(args[i], "^([^=]+)=(.+)$")
	assert(key and path, `bad argument {args[i]}`)
	local frames = parse(fs.readFile(path))
	assert(#frames > 0, `no MP3 frames in {path}`)
	rate = rate or frames[1].rate
	assert(frames[1].rate == rate, `{path}: sample rate {frames[1].rate} differs from {rate}`)
	local start = time
	for _, frame in frames do
		table.insert(parts, frame.bytes)
		time += frame.samples / frame.rate
	end
	print(string.format("%s %.3f %.3f", key, start + TRIM, time - TRIM))
	local gap = silence(frames[1])
	for _ = 1, GAP_FRAMES do
		table.insert(parts, gap)
		time += frames[1].samples / frames[1].rate
	end
end
local sheet = table.concat(parts)
fs.writeFile(out, sheet)
print(string.format("# total %.3f s, %d bytes", time, #sheet))
