import 'package:flutter_test/flutter_test.dart';
import 'package:greatllm/features/chat/data/datasources/groq_tts_data_sources.dart';

void main() {
  group('chunkTtsInput', () {
    test('empty / whitespace-only → no chunks', () {
      expect(chunkTtsInput(''), isEmpty);
      expect(chunkTtsInput('   \n  '), isEmpty);
    });

    test('short text fits in a single chunk', () {
      final chunks = chunkTtsInput('Hello there.', maxChars: 100);
      expect(chunks, ['Hello there.']);
    });

    test('splits long text on sentence boundaries within the cap', () {
      // Three ~8-char sentences; a cap of 20 should pack two per chunk and
      // break at a sentence end, not mid-sentence.
      final text = 'One two. Three four. Five six.';
      final chunks = chunkTtsInput(text, maxChars: 20);
      expect(chunks.every((c) => c.length <= 20), isTrue);
      // No chunk should start or end mid-word (boundaries are clean).
      expect(chunks.join(' ').replaceAll('  ', ' '), text);
    });

    test('falls back to a word boundary when no sentence end fits', () {
      final text = 'alpha bravo charlie delta echo foxtrot';
      final chunks = chunkTtsInput(text, maxChars: 15);
      expect(chunks.every((c) => c.length <= 15), isTrue);
      // Every chunk is whole words (no fragment like "char").
      for (final c in chunks) {
        expect(c.trim(), c);
        expect(c.contains('  '), isFalse);
      }
    });

    test('hard-cuts a single token longer than the cap', () {
      final text = 'x' * 25;
      final chunks = chunkTtsInput(text, maxChars: 10);
      expect(chunks, ['xxxxxxxxxx', 'xxxxxxxxxx', 'xxxxx']);
    });

    test('respects the maxChunks cap (drops the overflow)', () {
      final text = List.filled(10, 'word').join(' ');
      final chunks = chunkTtsInput(text, maxChars: 4, maxChunks: 3);
      expect(chunks.length, 3);
    });
  });
}
