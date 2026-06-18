import 'dart:async';
import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:injectable/injectable.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/error/exceptions.dart';

abstract class OpenAIDataSource {
  Stream<String> streamCompletion({
    required List<Map<String, String>> messages,
  });
}

@LazySingleton(as: OpenAIDataSource)
class OpenAIDataSourceImpl implements OpenAIDataSource {
  // Two distinct timeouts guard the stream:
  //   • connect  — AppConstants.requestTimeout: how long we wait for the server
  //                to ACCEPT the request (client.send). One-shot.
  //   • idle     — _idleTimeout: how long we tolerate NO data once the stream
  //                is open; reset on every chunk, fires if the server stalls.
  static const Duration _idleTimeout = Duration(seconds: 15);

  @override
  Stream<String> streamCompletion({
    required List<Map<String, String>> messages,
  }) {
    // Each call gets its own controller + client + timer (all per-stream, held
    // as locals in _startStream) so concurrent/background streams never share
    // state — switching conversations no longer kills an in-flight response.
    final controller = StreamController<String>();
    _startStream(messages, controller);
    return controller.stream;
  }

  Future<void> _startStream(
    List<Map<String, String>> messages,
    StreamController<String> controller,
  ) async {
    final client = http.Client();
    Timer? idleTimer;

    // Bind the request's lifetime to the subscription: when the listener
    // cancels (user taps Stop, or the BLoC tears the stream down), abort the
    // in-flight HTTP request instead of letting it download to completion.
    controller.onCancel = () {
      idleTimer?.cancel();
      client.close();
    };

    try {
      final request = http.Request(
        'POST',
        Uri.parse('${AppConstants.openAiBaseUrl}/chat/completions'),
      );

      request.headers.addAll({
        'Authorization': 'Bearer ${dotenv.env['OPENAI_API_KEY']!}',
        'Content-Type': 'application/json',
      });

      request.body = jsonEncode({
        'model': AppConstants.openAiModel,
        'stream': true,
        'messages': [
          {'role': 'system', 'content': AppConstants.systemPrompt},
          ...messages,
        ],
      });

      // Connect timeout: bail if the server is too slow to accept the request.
      final response = await client
          .send(request)
          .timeout(
            AppConstants.requestTimeout,
            onTimeout: () {
              client.close();
              throw StreamTimeoutException(
                'Connection timed out after ${AppConstants.requestTimeout.inSeconds}s',
              );
            },
          );

      if (response.statusCode != 200) {
        throw StreamException('OpenAI API error: ${response.statusCode}');
      }

      final buffer = StringBuffer();

      // Idle timeout: fires if NO chunk arrives within _idleTimeout. Reset on
      // every chunk; cancelled on completion / cancellation.
      void resetIdleTimer() {
        idleTimer?.cancel();
        idleTimer = Timer(_idleTimeout, () {
          if (!controller.isClosed) {
            controller.addError(
              StreamTimeoutException(
                'Stream stalled — no data for ${_idleTimeout.inSeconds}s',
              ),
            );
            controller.close();
          }
          client.close();
        });
      }

      resetIdleTimer(); // start before the loop
      await for (final chunk in response.stream.transform(utf8.decoder)) {
        resetIdleTimer(); // reset on every chunk
        buffer.write(chunk);

        // Process complete lines from buffer
        while (buffer.toString().contains('\n')) {
          final str = buffer.toString();
          final newlineIndex = str.indexOf('\n');
          final line = str.substring(0, newlineIndex).trim();
          buffer.clear();
          if (newlineIndex + 1 < str.length) {
            buffer.write(str.substring(newlineIndex + 1));
          }

          if (!line.startsWith('data: ')) continue;

          final data = line.substring(6).trim();
          if (data == '[DONE]') {
            await controller.close();
            client.close();
            return;
          }

          try {
            final json = jsonDecode(data) as Map<String, dynamic>;
            final choices = json['choices'] as List?;
            if (choices == null || choices.isEmpty) continue;

            final delta = choices[0]['delta'] as Map<String, dynamic>?;
            final token = delta?['content'] as String?;

            if (token != null && !controller.isClosed) {
              controller.add(token);
            }
          } catch (_) {
            // Skip malformed SSE data
          }
        }
      }

      if (!controller.isClosed) await controller.close();
    } on StreamTimeoutException catch (e) {
      // Preserve the timeout TYPE so the BLoC can show a friendly message
      // instead of a raw error (the generic catch below would flatten it).
      if (!controller.isClosed) {
        controller.addError(e);
        await controller.close();
      }
    } catch (e) {
      if (!controller.isClosed) {
        controller.addError(StreamException(e.toString()));
        await controller.close();
      }
    } finally {
      idleTimer?.cancel(); // covers normal completion, [DONE], and errors
      client.close();
    }
  }
}
