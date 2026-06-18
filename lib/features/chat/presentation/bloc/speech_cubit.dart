import 'dart:async';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/audio/wav_header.dart';
import '../../../../core/error/exceptions.dart';
import '../../domain/usecases/chat_usecases.dart';

// ─── SpeechState ──────────────────────────────────────────────────────────────

enum SpeechStatus { idle, connecting, playing }

class SpeechState extends Equatable {
  final SpeechStatus status;

  /// The message currently being spoken (null when idle).
  final String? activeMessageId;

  /// Set transiently when synthesis or playback fails (UI shows a SnackBar).
  final String? errorMessage;

  const SpeechState({
    this.status = SpeechStatus.idle,
    this.activeMessageId,
    this.errorMessage,
  });

  const SpeechState.idle() : this();

  /// Status *for a specific bubble* — idle unless that bubble is the active
  /// one, so each speaker button rebuilds only when its own state flips.
  SpeechStatus statusFor(String messageId) =>
      activeMessageId == messageId ? status : SpeechStatus.idle;

  @override
  List<Object?> get props => [status, activeMessageId, errorMessage];
}

/// Maps any speech failure to a user-safe message. [ServerException] messages
/// are already sanitised in the data layer; everything else (SoLoud engine
/// errors, unexpected types) collapses to a calm generic line — never a raw
/// `toString()` that could leak technical or account detail.
String friendlySpeechError(Object e) => switch (e) {
  ServerException() => e.message,
  _ => 'Couldn\'t play this response. Please try again.',
};

// ─── SpeechCubit ──────────────────────────────────────────────────────────────
// Real-time PCM playback via the SoLoud engine:
//
//   tap → emit playing (wave animation starts instantly) → stream WAV from
//   Groq → parse + strip the 44-byte WAV header → feed raw PCM chunks to a
//   released BufferStream as they arrive → when the HTTP stream ends we mark
//   the buffer ended; SoLoud fires `allInstancesFinished` the moment the last
//   sample plays out → emit idle (animation stops).
//
// Completion is driven by the audio engine itself (allInstancesFinished), not
// a timer, so the animation always stops exactly when playback finishes.
// A released BufferStream can only be played once, so replay re-creates the
// stream from the cached PCM — no second API call.

/// Cached audio: stripped PCM bytes plus the format parsed from the WAV header
/// so a replay rebuilds an identical stream.
class _CachedAudio {
  final Uint8List pcm;
  final int sampleRate;
  final Channels channels;
  final BufferType format;
  const _CachedAudio(this.pcm, this.sampleRate, this.channels, this.format);
}

@injectable
class SpeechCubit extends HydratedCubit<SpeechState> {
  final SynthesizeSpeechUseCase _synthesize;
  final SoLoud _soloud = SoLoud.instance;

  StreamSubscription<Uint8List>? _subscription; // Groq HTTP PCM stream
  StreamSubscription<void>? _finishedSub; // SoLoud allInstancesFinished
  AudioSource? _source; // current stream source

  // Monotonic token that serialises rapid taps. Each [toggle] captures the
  // current value; if a newer tap bumps it, the older invocation (and any of
  // its still-running stream callbacks) bails instead of racing — so we never
  // end up with two live subscriptions or two SoLoud sources at once.
  int _generation = 0;

  // Safety net for completion: SoLoud's `allInstancesFinished` is not always
  // delivered for a released buffer stream. Armed once the stream is marked
  // ended, sized to the expected remaining playback duration; if the engine
  // never signals completion it forces idle so the wave can't stick on screen.
  Timer? _completionWatchdog;

  // The WAV header (≥44 bytes) is buffered, parsed for format, then discarded.
  final List<int> _headerBuf = [];
  bool _headerParsed = false;

  // Accumulates stripped PCM for caching, alongside the parsed format.
  final BytesBuilder _pcmAccum = BytesBuilder();
  int _sampleRate = 24000;
  Channels _channels = Channels.mono;
  BufferType _format = BufferType.s16le;

  /// messageId → decoded audio for instant replay without a second API call.
  /// Bounded to [_maxCacheEntries] (FIFO) so long sessions don't leak memory.
  final Map<String, _CachedAudio> _cache = {};
  static const _maxCacheEntries = 10;

  SpeechCubit(this._synthesize) : super(const SpeechState.idle());

  /// Tap handler: start speaking [messageId], or stop if already active.
  Future<void> toggle(String messageId, String text) async {
    // Claim this tap. Any tap already in flight is now stale and will bail at
    // its next generation check.
    final myGen = ++_generation;

    if (state.statusFor(messageId) != SpeechStatus.idle) {
      await stop();
      return;
    }

    await stop();
    if (isClosed || myGen != _generation) return;

    // Spinner (not the wave) shows the instant the user taps; a fresh state
    // also clears any lingering errorMessage from a previous failure.
    emit(
      SpeechState(status: SpeechStatus.connecting, activeMessageId: messageId),
    );

    try {
      if (!_soloud.isInitialized) await _soloud.init();
    } catch (e) {
      if (myGen == _generation) _fail(e);
      return;
    }
    if (isClosed || myGen != _generation) return;

    // ── Cache hit: rebuild the stream and feed it all, then mark ended ──
    final cached = _cache[messageId];
    if (cached != null) {
      final source = _newStream(
        myGen,
        messageId,
        cached.sampleRate,
        cached.channels,
        cached.format,
      );
      if (source == null) return;
      _safeAdd(source, cached.pcm);
      _safeEnd(source);
      _armCompletionWatchdog(
        messageId,
        cached.pcm.length,
        cached.sampleRate,
        cached.channels,
        cached.format,
      );
      return;
    }

    // ── Live: parse header → create stream → feed PCM as it streams in ──
    _headerParsed = false;
    _headerBuf.clear();
    _pcmAccum.clear();

    _subscription = _synthesize(SynthesizeSpeechParams(text: text)).listen(
      (chunk) => _onChunk(myGen, messageId, chunk),
      onError: (Object e) {
        if (myGen != _generation) return;
        _subscription = null;
        _fail(e);
        final s = _source;
        if (s != null) _disposeSource(s);
      },
      onDone: () {
        if (myGen != _generation) return;
        _subscription = null;
        final s = _source;
        if (s != null) {
          _cacheCurrent(messageId);
          _safeEnd(s); // allInstancesFinished fires once the buffer drains
          _armCompletionWatchdog(
            messageId,
            _pcmAccum.length,
            _sampleRate,
            _channels,
            _format,
          );
        } else if (!isClosed && state.activeMessageId == messageId) {
          // Stream ended before a full header arrived — nothing to play.
          emit(const SpeechState.idle());
        }
      },
    );
  }

  // Past this many buffered header bytes without finding a `data` chunk, give
  // up parsing and assume Groq's documented canonical format.
  static const _headerParseCap = 4096;

  void _onChunk(int myGen, String messageId, Uint8List chunk) {
    if (myGen != _generation) return; // superseded by a newer tap
    if (_headerParsed) {
      _pcmAccum.add(chunk);
      final s = _source;
      if (s != null) _safeAdd(s, chunk);
      return;
    }

    _headerBuf.addAll(chunk);
    final buf = Uint8List.fromList(_headerBuf);

    // Walk the RIFF chunks for the format + PCM offset. Tolerates non-canonical
    // headers (extra chunks before `data`) that a fixed 44-byte strip would
    // play as noise. Wait for more bytes until we reach `data` (or hit the cap).
    var info = parseWavHeader(buf);
    if (info == null) {
      if (_headerBuf.length < _headerParseCap) return; // need more header bytes
      info = kDefaultWavInfo; // malformed / over-long → documented defaults
    }

    _headerParsed = true;
    _headerBuf.clear();
    _sampleRate = info.sampleRate;
    _channels = info.channels;
    _format = info.format;

    final source = _newStream(
      myGen,
      messageId,
      _sampleRate,
      _channels,
      _format,
    );
    if (source == null) return;

    // Everything from the data chunk body onward is raw PCM.
    final pcm = info.pcmStart < buf.length
        ? Uint8List.sublistView(buf, info.pcmStart)
        : Uint8List(0);
    if (pcm.isNotEmpty) {
      _pcmAccum.add(pcm);
      _safeAdd(source, pcm);
    }
  }

  /// Creates a released PCM buffer stream, wires completion → idle, and plays.
  /// Returns null (after emitting an error) if creation/playback fails.
  AudioSource? _newStream(
    int myGen,
    String messageId,
    int sampleRate,
    Channels channels,
    BufferType format,
  ) {
    if (myGen != _generation) return null; // superseded while connecting
    try {
      final source = _soloud.setBufferStream(
        bufferingType: BufferingType.released,
        bufferingTimeNeeds: 0.5,
        sampleRate: sampleRate,
        channels: channels,
        format: format,
      );
      _source = source;

      // Engine-driven completion: stops the wave exactly when audio ends.
      _finishedSub = source.allInstancesFinished.listen((_) {
        _completionWatchdog?.cancel();
        _completionWatchdog = null;
        if (!isClosed && state.activeMessageId == messageId) {
          emit(const SpeechState.idle());
        }
        _disposeSource(source);
      });

      _soloud.play(source);
      // Audio is now flowing — swap the spinner for the live wave animation.
      if (!isClosed && state.activeMessageId == messageId) {
        emit(
          SpeechState(status: SpeechStatus.playing, activeMessageId: messageId),
        );
      }
      return source;
    } catch (e) {
      _fail(e);
      return null;
    }
  }

  /// Arms the completion safety net once the buffer is marked ended. We can't
  /// rely solely on [AudioSource.allInstancesFinished] for a released buffer
  /// stream, so we also compute the remaining playback time from the PCM size
  /// (bytes ÷ (sampleRate × channels × bytesPerSample)) and force idle a short
  /// margin after it should have finished — whichever signal lands first wins.
  void _armCompletionWatchdog(
    String messageId,
    int pcmBytes,
    int sampleRate,
    Channels channels,
    BufferType format,
  ) {
    _completionWatchdog?.cancel();
    final bytesPerSample = switch (format) {
      BufferType.s8 => 1,
      BufferType.s32le => 4,
      _ => 2, // s16le and any unexpected value
    };
    final ch = channels == Channels.stereo ? 2 : 1;
    final bytesPerSecond = sampleRate * ch * bytesPerSample;
    final ms = bytesPerSecond > 0
        ? (pcmBytes / bytesPerSecond * 1000).ceil()
        : 0;
    _completionWatchdog = Timer(Duration(milliseconds: ms + 2000), () {
      _completionWatchdog = null;
      if (!isClosed && state.activeMessageId == messageId) {
        emit(const SpeechState.idle());
      }
      final s = _source;
      if (s != null) _disposeSource(s);
    });
  }

  void _cacheCurrent(String messageId) {
    if (_cache.length >= _maxCacheEntries) _cache.remove(_cache.keys.first);
    _cache[messageId] = _CachedAudio(
      _pcmAccum.toBytes(),
      _sampleRate,
      _channels,
      _format,
    );
  }

  void _safeAdd(AudioSource source, Uint8List bytes) {
    if (bytes.isEmpty) return;
    try {
      _soloud.addAudioDataStream(source, bytes);
    } catch (_) {
      // Source disposed, or buffer full / already ended — safe to ignore.
    }
  }

  void _safeEnd(AudioSource source) {
    try {
      _soloud.setDataIsEnded(source);
    } catch (_) {}
  }

  void _fail(Object e) {
    if (!isClosed) {
      emit(
        SpeechState(
          status: SpeechStatus.idle,
          errorMessage: friendlySpeechError(e),
        ),
      );
    }
  }

  Future<void> _disposeSource(AudioSource source) async {
    await _finishedSub?.cancel();
    _finishedSub = null;
    if (_source == source) _source = null;
    try {
      await _soloud.disposeSource(source);
    } catch (_) {}
  }

  Future<void> stop() async {
    _completionWatchdog?.cancel();
    _completionWatchdog = null;
    await _subscription?.cancel();
    _subscription = null;
    _headerBuf.clear();
    _headerParsed = false;
    _pcmAccum.clear();
    final source = _source;
    if (source != null) await _disposeSource(source);
    if (!isClosed) emit(const SpeechState.idle());
  }

  @override
  SpeechState? fromJson(Map<String, dynamic> json) => null;

  @override
  Map<String, dynamic>? toJson(SpeechState state) => null;

  @override
  Future<void> close() async {
    _completionWatchdog?.cancel();
    await _subscription?.cancel();
    await _finishedSub?.cancel();
    final source = _source;
    if (source != null) {
      try {
        await _soloud.disposeSource(source);
      } catch (_) {}
    }
    // The SoLoud engine is a process-wide singleton; leave it initialized for
    // the app's lifetime rather than deiniting per-cubit.
    return super.close();
  }
}
