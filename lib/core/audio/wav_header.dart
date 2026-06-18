import 'dart:typed_data';

import 'package:flutter_soloud/flutter_soloud.dart';

/// Format + payload offset decoded from a WAV (`RIFF`/`WAVE`) header.
class WavInfo {
  /// Byte offset where raw PCM begins (start of the `data` chunk body).
  final int pcmStart;
  final int sampleRate;
  final Channels channels;
  final BufferType format;

  const WavInfo({
    required this.pcmStart,
    required this.sampleRate,
    required this.channels,
    required this.format,
  });
}

/// Canonical TTS output when a header can't be parsed: 24 kHz mono 16-bit,
/// canonical 44-byte header. Matches OpenAI's `wav`/`pcm` speech output.
const WavInfo kDefaultWavInfo = WavInfo(
  pcmStart: 44,
  sampleRate: 24000,
  channels: Channels.mono,
  format: BufferType.s16le,
);

/// Walks the RIFF chunk list to read `fmt ` (channels / sample-rate / bits) and
/// locate the `data` chunk — tolerant of extra chunks (`LIST`, `fact`, …) some
/// encoders place before `data`, which a fixed 44-byte assumption would
/// mistakenly feed to the player as audio.
///
/// Returns `null` when the buffer doesn't yet contain enough bytes to reach the
/// `data` chunk header (the caller should accumulate more and retry — or fall
/// back to [kDefaultWavInfo] past a sane cap).
WavInfo? parseWavHeader(Uint8List buf) {
  // 'RIFF'(4) + size(4) + 'WAVE'(4), then chunks.
  if (buf.length < 12) return null;
  if (_tag(buf, 0) != 'RIFF' || _tag(buf, 8) != 'WAVE') return null;

  int? sampleRate;
  Channels? channels;
  BufferType? format;

  var o = 12;
  while (o + 8 <= buf.length) {
    final id = _tag(buf, o);
    final size = ByteData.sublistView(
      buf,
      o + 4,
      o + 8,
    ).getUint32(0, Endian.little);
    final body = o + 8;

    if (id == 'fmt ') {
      if (body + 16 > buf.length) return null; // need the whole fmt chunk
      final bd = ByteData.sublistView(buf, body, body + 16);
      final ch = bd.getUint16(2, Endian.little);
      final sr = bd.getUint32(4, Endian.little);
      final bits = bd.getUint16(14, Endian.little);
      sampleRate = sr > 0 ? sr : 24000;
      channels = ch == 2 ? Channels.stereo : Channels.mono;
      format = switch (bits) {
        8 => BufferType.s8,
        32 => BufferType.s32le,
        _ => BufferType.s16le,
      };
    } else if (id == 'data') {
      // PCM starts at the data chunk body. If we never saw a valid fmt chunk,
      // fall back to defaults for the format fields.
      return WavInfo(
        pcmStart: body,
        sampleRate: sampleRate ?? kDefaultWavInfo.sampleRate,
        channels: channels ?? kDefaultWavInfo.channels,
        format: format ?? kDefaultWavInfo.format,
      );
    }

    // Chunks are word-aligned: an odd size is followed by a pad byte.
    o = body + size + (size.isOdd ? 1 : 0);
  }

  return null; // haven't reached the data chunk yet
}

String _tag(Uint8List b, int offset) =>
    String.fromCharCodes(b, offset, offset + 4);
