import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Offline voice playback service for MidnightChef's pre-rendered Mako/Neno `.m4a` clips.
/// Safely no-ops in headless widget tests or when a clip is not yet bundled.
class VoiceGuidanceService {
  VoiceGuidanceService({AudioPlayer? player})
      : _player = player ?? _tryCreatePlayer();

  final AudioPlayer? _player;
  final ValueNotifier<bool> isSpeaking = ValueNotifier<bool>(false);

  static AudioPlayer? _tryCreatePlayer() {
    try {
      return AudioPlayer();
    } catch (_) {
      return null;
    }
  }

  Future<void> playStep({
    required String recipeId,
    required int stepNumber,
    required String persona,
    required bool enabled,
  }) async {
    await stop();
    if (!enabled || _player == null) return;

    final preferred = 'audio/$persona/${recipeId}_step_$stepNumber.m4a';
    final fallback = 'audio/buddy/${recipeId}_step_$stepNumber.m4a';

    final assetPath = await _resolveExistingAsset(preferred, fallback);
    if (assetPath == null) return;

    try {
      isSpeaking.value = true;
      await _player.play(AssetSource(assetPath));
      _player.onPlayerComplete.first.then((_) {
        isSpeaking.value = false;
      }).catchError((_) {
        isSpeaking.value = false;
      });
    } catch (_) {
      isSpeaking.value = false;
    }
  }

  Future<String?> _resolveExistingAsset(
    String preferred,
    String fallback,
  ) async {
    for (final candidate in [preferred, if (fallback != preferred) fallback]) {
      try {
        await rootBundle.load('assets/$candidate');
        return candidate;
      } catch (_) {
        // Asset not bundled yet; try next candidate.
      }
    }
    return null;
  }

  Future<void> stop() async {
    isSpeaking.value = false;
    try {
      await _player?.stop();
    } catch (_) {}
  }

  void dispose() {
    isSpeaking.dispose();
    try {
      _player?.dispose();
    } catch (_) {}
  }
}
