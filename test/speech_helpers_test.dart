import 'dart:typed_data';

import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greatllm/core/error/exceptions.dart';
import 'package:greatllm/core/audio/wav_header.dart';
import 'package:greatllm/features/chat/presentation/bloc/speech_cubit.dart';

/// Builds a canonical WAV header (optionally with extra chunks inserted before
/// `data`, and an optional trailing PCM body).
Uint8List buildWav({
  int channels = 1,
  int sampleRate = 24000,
  int bits = 16,
  List<int> extraChunks = const [],
  List<int> pcm = const [],
}) {
  final b = BytesBuilder();
  void str(String s) => b.add(s.codeUnits);
  void u32(int v) =>
      b.add((ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List());
  void u16(int v) =>
      b.add((ByteData(2)..setUint16(0, v, Endian.little)).buffer.asUint8List());

  str('RIFF');
  u32(0); // riff size (unused by the parser)
  str('WAVE');
  str('fmt ');
  u32(16);
  u16(1); // PCM
  u16(channels);
  u32(sampleRate);
  u32(sampleRate * channels * bits ~/ 8); // byte rate
  u16(channels * bits ~/ 8); // block align
  u16(bits);
  b.add(extraChunks);
  str('data');
  u32(pcm.length);
  b.add(pcm);
  return b.toBytes();
}

/// A `LIST` chunk of [payload] length, as some encoders emit before `data`.
List<int> listChunk(int payload) {
  final b = BytesBuilder();
  b.add('LIST'.codeUnits);
  b.add((ByteData(4)..setUint32(0, payload, Endian.little)).buffer.asUint8List());
  b.add(List.filled(payload, 0));
  return b.toBytes();
}

void main() {
  group('parseWavHeader', () {
    test('canonical 44-byte header → format + pcmStart == 44', () {
      final info = parseWavHeader(buildWav());
      expect(info, isNotNull);
      expect(info!.pcmStart, 44);
      expect(info.sampleRate, 24000);
      expect(info.channels, Channels.mono);
      expect(info.format, BufferType.s16le);
    });

    test('stereo / 32-bit fmt is read correctly', () {
      final info = parseWavHeader(
        buildWav(channels: 2, sampleRate: 48000, bits: 32),
      );
      expect(info!.sampleRate, 48000);
      expect(info.channels, Channels.stereo);
      expect(info.format, BufferType.s32le);
    });

    test('extra LIST chunk before data shifts pcmStart past it', () {
      final extra = listChunk(4); // 4 (id) + 4 (size) + 4 (payload) = 12 bytes
      final info = parseWavHeader(buildWav(extraChunks: extra));
      expect(info!.pcmStart, 44 + 12);
    });

    test('truncated buffer (no data chunk yet) → null', () {
      final full = buildWav();
      expect(parseWavHeader(full.sublist(0, 30)), isNull);
    });

    test('non-WAV bytes → null', () {
      expect(parseWavHeader(Uint8List.fromList(List.filled(20, 0))), isNull);
    });
  });

  group('friendlySpeechError', () {
    test('ServerException passes its (already sanitized) message through', () {
      expect(friendlySpeechError(const ServerException('Timed out')), 'Timed out');
    });

    test('any other error collapses to the generic message', () {
      expect(
        friendlySpeechError(Exception('socket boom')),
        "Couldn't play this response. Please try again.",
      );
    });
  });
}
