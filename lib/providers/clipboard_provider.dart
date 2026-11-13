import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ClipboardState {
  final String? detectedUrl;
  final bool hasDismissed;

  const ClipboardState({
    this.detectedUrl,
    this.hasDismissed = false,
  });

  ClipboardState copyWith({
    String? detectedUrl,
    bool? hasDismissed,
  }) {
    return ClipboardState(
      detectedUrl: detectedUrl ?? this.detectedUrl,
      hasDismissed: hasDismissed ?? this.hasDismissed,
    );
  }
}

class ClipboardNotifier extends Notifier<ClipboardState> {
  @override
  ClipboardState build() => const ClipboardState();

  Future<void> checkClipboard() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim();
      if (text != null && _isLikelyUrl(text)) {
        if (state.detectedUrl != text) {
          state = ClipboardState(detectedUrl: text, hasDismissed: false);
        }
      }
    } catch (_) {
      // Ignore clipboard permission or read errors
    }
  }

  void dismiss() {
    state = state.copyWith(hasDismissed: true);
  }

  void clear() {
    state = const ClipboardState();
  }

  bool _isLikelyUrl(String text) {
    if (!text.startsWith('http://') && !text.startsWith('https://')) {
      return false;
    }
    final uri = Uri.tryParse(text);
    return uri != null && uri.hasAuthority;
  }
}

final clipboardProvider =
    NotifierProvider<ClipboardNotifier, ClipboardState>(ClipboardNotifier.new);
