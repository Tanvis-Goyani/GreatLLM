import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:injectable/injectable.dart';

import '../../../../core/audio/wav_header.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/error/exceptions.dart';

/// Turns assistant text into spoken audio via OpenAI's OpenAI-compatible
/// text-to-speech endpoint (`POST /audio/speech`).
///
/// Long replies exceed any provider's per-request cap (OpenAI tts-1 = 4096
/// chars), so the text is split into [AppConstants.ttsMaxInputChars]-sized
/// chunks and synthesized sequentially. The first chunk is streamed as a full
/// WAV (header + PCM) so the player gets the format it needs and playback starts
/// as the first bytes arrive; every later chunk has its WAV header stripped and
/// only its PCM is forwarded, so downstream sees one continuous WAV stream and
/// the whole reply plays back-to-back without a gap.
abstract class TtsDataSource {
  Stream<Uint8List> synthesize(String text);
}

@LazySingleton(as: TtsDataSource)
class GroqTtsDataSourceImpl implements TtsDataSource {
  @override
  Stream<Uint8List> synthesize(String text) {
    final client = http.Client();
    // Stop the download when the consumer stops listening (user taps stop or
    // switches bubble): closing the client aborts the in-flight HTTP response
    // instead of draining the whole audio body to completion.
    final controller = StreamController<Uint8List>(
      onCancel: () => client.close(),
    );
    _run(controller, client, text);
    return controller.stream;
  }

  Future<void> _run(
    StreamController<Uint8List> controller,
    http.Client client,
    String text,
  ) async {
    try {
      final chunks = chunkTtsInput(text);
      // Nothing to speak (empty or whitespace-only bubble): don't call the API
      // with empty input — that just comes back as a spurious failure.
      if (chunks.isEmpty) {
        throw const ServerException('Nothing to read out for this message.');
      }

      var first = true;
      for (final chunk in chunks) {
        // User tapped stop / a newer tap superseded this one: bail mid-loop
        // rather than firing the remaining chunk requests.
        if (controller.isClosed) return;

        final response = await _sendWithRetry(client, chunk);
        if (controller.isClosed) return;

        if (response.statusCode != 200) {
          // Drain the body so the connection is released, but never surface it
          // to the user — the API error body can echo request/account details.
          await response.stream.drain<void>();
          throw ServerException(
            response.statusCode == 429
                ? 'Voice is busy right now — try again in a moment.'
                : "Couldn't generate the voice. Please try again.",
          );
        }

        if (first) {
          // First chunk: stream the WAV (header + PCM) straight through so the
          // player parses the format and starts playing as bytes arrive. Time
          // out a stalled connection so a hung response surfaces as an error
          // instead of hanging the speaking animation forever.
          await for (final bytes in response.stream.timeout(
            AppConstants.requestTimeout,
          )) {
            if (controller.isClosed) return;
            controller.add(Uint8List.fromList(bytes));
          }
          first = false;
        } else {
          // Later chunks: each is its own complete WAV. Buffer it, strip the
          // header, and forward PCM only — this chunk's download overlaps the
          // previous chunk's (longer) playback, so the stream stays seamless.
          final builder = BytesBuilder();
          await for (final bytes in response.stream.timeout(
            AppConstants.requestTimeout,
          )) {
            if (controller.isClosed) return;
            builder.add(bytes);
          }
          final pcm = _stripWavHeader(builder.toBytes());
          if (pcm.isNotEmpty) controller.add(pcm);
        }
      }
      if (!controller.isClosed) controller.close();
    } on ServerException catch (e) {
      if (!controller.isClosed) {
        controller.addError(e);
        controller.close();
      }
    } catch (e) {
      // Never surface a raw error (socket/TLS detail, null-check, etc.) — map
      // anything unexpected to a calm, fixed message.
      if (!controller.isClosed) {
        controller.addError(
          const ServerException(
            "Couldn't reach the voice service. Check your connection and try again.",
          ),
        );
        controller.close();
      }
    } finally {
      client.close();
    }
  }

  /// Sends a single chunk, retrying ONCE on a 429 (honouring `Retry-After`)
  /// before giving up — rather than surfacing a raw "(429)" to the user.
  Future<http.StreamedResponse> _sendWithRetry(
    http.Client client,
    String input,
  ) async {
    var response = await _send(client, input);
    if (response.statusCode == 429) {
      await response.stream.drain<void>();
      await Future<void>.delayed(_retryAfter(response));
      response = await _send(client, input);
    }
    return response;
  }

  /// Builds and sends a single TTS request. Bounds the connect phase — the
  /// per-chunk timeout above only covers bytes AFTER headers arrive, so a
  /// stalled connect would otherwise hang the "connecting" spinner forever.
  Future<http.StreamedResponse> _send(http.Client client, String input) {
    // TTS-only overrides (set in .env) point voice generation at an
    // OpenAI-compatible endpoint without touching chat. Each falls back to the
    // OpenAI defaults in [AppConstants]; the key falls back to OPENAI_API_KEY.
    final baseUrl = dotenv.env['TTS_BASE_URL'] ?? AppConstants.ttsBaseUrl;
    final apiKey = dotenv.env['TTS_API_KEY'] ?? dotenv.env['OPENAI_API_KEY']!;
    final model = dotenv.env['TTS_MODEL'] ?? AppConstants.ttsModel;
    final voice = dotenv.env['TTS_VOICE'] ?? AppConstants.ttsVoice;

    final request = http.Request('POST', Uri.parse('$baseUrl/audio/speech'));
    request.headers['Authorization'] = 'Bearer $apiKey';
    request.headers['Content-Type'] = 'application/json';
    request.body = jsonEncode({
      'model': model,
      'voice': voice,
      'input': input,
      'response_format': AppConstants.ttsResponseFormat,
    });
    return client
        .send(request)
        .timeout(
          AppConstants.requestTimeout,
          onTimeout: () => throw const ServerException(
            'Voice generation timed out. Please try again.',
          ),
        );
  }

  /// Delay before retrying a 429: the server's `Retry-After` (seconds) capped
  /// to a few seconds so the user isn't left waiting, defaulting to 1s.
  Duration _retryAfter(http.StreamedResponse response) {
    final header = int.tryParse(response.headers['retry-after'] ?? '');
    final seconds = (header ?? 1).clamp(1, 3);
    return Duration(seconds: seconds);
  }

  /// Strips the WAV/RIFF header off a complete chunk so only its PCM body is
  /// forwarded (chunks 2..N append to the stream the first chunk's header
  /// already described). Falls back to the canonical 44-byte offset if the
  /// header can't be parsed.
  Uint8List _stripWavHeader(Uint8List bytes) {
    final info = parseWavHeader(bytes);
    final start = info?.pcmStart ?? kDefaultWavInfo.pcmStart;
    return start < bytes.length
        ? Uint8List.sublistView(bytes, start)
        : Uint8List(0);
  }
}

/// Splits [text] into chunks no longer than [maxChars], preferring sentence
/// boundaries (`. ! ? \n`) then a word boundary, so a chunk break never lands
/// mid-word. A single token longer than the cap is hard-cut. Bounded to
/// [maxChunks] so a pathologically long reply can't fan out into hundreds of
/// API calls — defaults come from [AppConstants]. Pure + top-level so the
/// splitting can be unit-tested directly.
List<String> chunkTtsInput(
  String text, {
  int maxChars = AppConstants.ttsMaxInputChars,
  int maxChunks = AppConstants.ttsMaxChunks,
}) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return const [];

  final chunks = <String>[];
  var start = 0;
  while (start < trimmed.length && chunks.length < maxChunks) {
    if (trimmed.length - start <= maxChars) {
      chunks.add(trimmed.substring(start).trim());
      break;
    }
    final window = trimmed.substring(start, start + maxChars);
    // Prefer the last sentence end, then the last space; else hard-cut.
    var cut = _lastSentenceEnd(window);
    if (cut <= 0) cut = window.lastIndexOf(' ');
    if (cut <= 0) cut = maxChars;
    chunks.add(trimmed.substring(start, start + cut).trim());
    start += cut;
  }
  chunks.removeWhere((c) => c.isEmpty);
  return chunks;
}

/// Index just past the last sentence-ending punctuation in [s], or -1.
int _lastSentenceEnd(String s) {
  for (var i = s.length - 1; i >= 0; i--) {
    final c = s[i];
    if (c == '.' || c == '!' || c == '?' || c == '\n') return i + 1;
  }
  return -1;
}
