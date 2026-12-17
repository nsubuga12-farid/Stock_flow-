import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'theme.dart';
import 'widgets/common/common.dart';

enum VoiceCommandKind { search, addStock, lowStock, unknown }

/// A parsed voice/text command. [item] and [amount] are filled for the intents
/// that need them.
class VoiceCommand {
  const VoiceCommand._(this.kind, this.item, this.amount);

  final VoiceCommandKind kind;
  final String item;
  final int? amount;

  factory VoiceCommand.parse(String input) {
    final text = input.trim().replaceFirst(RegExp(r'[.!?]+$'), '');
    final lower = text.toLowerCase();

    final add = RegExp(r'^add\s+(\d+)\s+(?:units?\s+)?of\s+(.+)$')
        .firstMatch(lower);
    if (add != null) {
      return VoiceCommand._(
        VoiceCommandKind.addStock,
        add.group(2)!.trim(),
        int.tryParse(add.group(1)!),
      );
    }

    final search = RegExp(r'^search\s+(?:for\s+)?(.+)$').firstMatch(lower);
    if (search != null) {
      return VoiceCommand._(
        VoiceCommandKind.search,
        search.group(1)!.trim(),
        null,
      );
    }

    if (lower.contains('low') && lower.contains('stock')) {
      return const VoiceCommand._(VoiceCommandKind.lowStock, '', null);
    }
    return VoiceCommand._(VoiceCommandKind.unknown, text, null);
  }
}

/// Wraps `speech_to_text` and `flutter_tts` with friendly, user-facing error
/// messages so the UI never has to interpret platform error codes.
class VoiceAssistantService {
  final SpeechToText _speech = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  static const String permissionError =
      'Microphone permission denied. Enable it in your device settings to use voice commands.';
  static const String noSpeechError =
      'No speech detected. Try again or type your command.';
  static const String genericError =
      'Voice recognition failed. Please try again or type your command.';

  bool _initialized = false;
  String? _lastError;

  String? get lastError => _lastError;

  Future<bool> initialize() async {
    if (_initialized) return true;
    try {
      _initialized = await _speech.initialize(
        onError: (error) => _lastError = _friendlyError(error.errorMsg),
      );
    } catch (_) {
      _initialized = false;
    }
    if (!_initialized) _lastError = permissionError;
    return _initialized;
  }

  /// Starts one push-to-talk session and returns the final transcript, or
  /// null with [lastError] set to a message safe to show in a SnackBar.
  Future<String?> listen({Duration timeout = const Duration(seconds: 10)}) async {
    _lastError = null;
    if (!await initialize()) return null;

    bool permission;
    try {
      permission = await _speech.hasPermission;
    } catch (_) {
      permission = false;
    }
    if (!permission) {
      _lastError = permissionError;
      return null;
    }

    final completer = Completer<String?>();
    try {
      await _speech.listen(
        onResult: (result) {
          if (!result.finalResult) return;
          final words = result.recognizedWords.trim();
          if (!completer.isCompleted) {
            completer.complete(words.isEmpty ? null : words);
          }
        },
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.confirmation,
          partialResults: true,
          cancelOnError: true,
        ),
      );
      return await completer.future.timeout(
        timeout,
        onTimeout: () => null,
      );
    } catch (_) {
      _lastError ??= genericError;
      return null;
    } finally {
      if (!completer.isCompleted) completer.complete(null);
      _lastError ??= noSpeechError;
      try {
        await _speech.stop();
      } catch (_) {
        // The recogniser may already have stopped after a final result.
      }
    }
  }

  Future<void> speak(String text) async {
    try {
      await _tts.setSpeechRate(0.9);
      await _tts.speak(text);
    } catch (_) {
      // Speech output is a bonus; the SnackBar still carries the answer.
    }
  }

  Future<void> dispose() async {
    try {
      await _speech.cancel();
    } catch (_) {
      // Nothing to cancel if recognition was never started.
    }
    _tts.stop();
  }

  static String _friendlyError(String code) {
    final value = code.toLowerCase();
    if (value.contains('permission') ||
        value.contains('not_allowed') ||
        value.contains('denied')) {
      return permissionError;
    }
    if (value.contains('no_speech') || value.contains('timeout')) {
      return noSpeechError;
    }
    return genericError;
  }
}

/// Floating push-to-talk control with a text fallback. The pulsing ring is
/// skipped when the user has reduced motion enabled.
class VoiceAssistantFab extends StatefulWidget {
  const VoiceAssistantFab({
    super.key,
    required this.voice,
    required this.onCommand,
  });

  final VoiceAssistantService voice;
  final ValueChanged<VoiceCommand> onCommand;

  @override
  State<VoiceAssistantFab> createState() => _VoiceAssistantFabState();
}

class _VoiceAssistantFabState extends State<VoiceAssistantFab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  bool _listening = false;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _startListening() async {
    if (_listening) return;
    setState(() => _listening = true);
    if (!MediaQuery.disableAnimationsOf(context)) {
      _pulse.repeat(reverse: true);
    }
    try {
      final words = await widget.voice.listen();
      if (!mounted) return;
      if (words == null) {
        _snack(widget.voice.lastError ?? VoiceAssistantService.noSpeechError);
        return;
      }
      _dispatch(words);
    } catch (_) {
      _snack(VoiceAssistantService.genericError);
    } finally {
      if (mounted) {
        _pulse
          ..stop()
          ..reset();
        setState(() => _listening = false);
      }
    }
  }

  void _dispatch(String words) {
    final command = VoiceCommand.parse(words);
    if (command.kind == VoiceCommandKind.unknown) {
      _snack(
        'Command not recognised: "$words". Try "Search for ...", '
        '"Add 20 units of ..." or "What is low on stock?".',
      );
      return;
    }
    widget.onCommand(command);
  }

  void _openTextFallback() {
    showDialog<String>(
      context: context,
      builder: (ctx) => const _VoiceTextDialog(),
    ).then((value) {
      if (value == null || value.trim().isEmpty || !mounted) return;
      _dispatch(value);
    });
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final activeColor = _listening ? AppColors.red : AppColors.blue;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      AppTappable(
        label: _listening
            ? 'Listening for a voice command'
            : 'Start a voice command',
        hint: 'Speak a command such as Search for mouse',
        onTap: _listening ? null : _startListening,
        borderRadius: BorderRadius.circular(30),
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (context, child) => Transform.scale(
            scale: reducedMotion ? 1 : 1 + _pulse.value * 0.12,
            child: Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: activeColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: activeColor.withValues(alpha: .35),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  )
                ],
              ),
              child: Icon(
                _listening ? Icons.mic_none_rounded : Icons.mic_rounded,
                color: Colors.white,
                size: 26,
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 10),
      AppTappable(
        label: 'Type a voice command',
        hint: 'Opens a text box so you can type the command',
        onTap: _openTextFallback,
        borderRadius: BorderRadius.circular(30),
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: surfaceOf(context),
            shape: BoxShape.circle,
            border: Border.all(color: inputBorderOf(context)),
          ),
          child: Icon(Icons.keyboard_rounded,
              color: Theme.of(context).colorScheme.onSurface, size: 21),
        ),
      ),
    ]);
  }
}

/// Owns its controller so it is disposed with the dialog, not on pop.
class _VoiceTextDialog extends StatefulWidget {
  const _VoiceTextDialog();

  @override
  State<_VoiceTextDialog> createState() => _VoiceTextDialogState();
}

class _VoiceTextDialogState extends State<_VoiceTextDialog> {
  final _field = TextEditingController();

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Type a command'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Search for an item, add units, or ask what is low on stock.',
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: 320,
              child: AppTextField(
                label: 'Voice command',
                controller: _field,
                onSubmitted: (value) => Navigator.pop(context, value),
              ),
            ),
          ],
        ),
        actions: [
          AppButton(
            label: 'Cancel',
            variant: AppButtonVariant.text,
            onPressed: () => Navigator.pop(context),
          ),
          AppButton(
            label: 'Run command',
            onPressed: () => Navigator.pop(context, _field.text),
          ),
        ],
      );
}
