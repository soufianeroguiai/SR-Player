import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart' hide Playlist;
import 'package:media_kit/src/player/native/player/real.dart';

class EqualizerService {
  EqualizerService._();
  static final EqualizerService instance = EqualizerService._();

  static const List<int> frequencies = [
    60, 170, 310, 600, 1000, 3000, 6000, 12000, 14000, 16000
  ];

  static const Map<String, List<double>> presets = {
    'off': [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    'rock': [5, 4, 2, 0, -1, 0, 2, 4, 5, 5],
    'pop': [-1, 2, 4, 3, 0, -1, -1, 2, 3, 3],
    'movie': [4, 3, 2, 1, 0, 1, 2, 3, 3, 4],
    'classical': [3, 2, 0, 0, -1, -1, 0, 2, 3, 4],
    'jazz': [2, 1, 0, 1, 2, 2, 1, 1, 2, 3],
    'speech': [-3, -2, 0, 3, 5, 5, 4, 2, 0, -1],
    'bass': [6, 5, 4, 2, 0, 0, 0, 0, 0, 0],
    'vocal': [-3, -2, 0, 3, 5, 5, 4, 2, 0, -1],
  };

  List<String> buildChain(List<double> gains, int sampleRate) {
    final nyquist = (sampleRate <= 0 ? 44100 : sampleRate) / 2.0;
    final parts = <String>[];
    for (var i = 0; i < gains.length && i < frequencies.length; i++) {
      final g = gains[i].clamp(-15.0, 15.0);
      if (g.abs() < 0.1) continue;
      if (frequencies[i] >= nyquist * 0.95) continue;
      parts.add(
          'equalizer=f=${frequencies[i]}:t=o:w=1:g=${g.toStringAsFixed(1)}');
    }
    return parts;
  }

  Future<bool> apply(
    NativePlayer native, {
    required List<double> gains,
    required int sampleRate,
  }) async {
    try {
      final parts = buildChain(gains, sampleRate);
      final af = parts.isEmpty ? '' : 'lavfi=[${parts.join(',')}]';
      await native.setProperty('af', af);
      return true;
    } catch (e) {
      debugPrint('EqualizerService.apply: $e');
      return false;
    }
  }

  Future<bool> applyWithRetry(
    NativePlayer native, {
    required List<double> gains,
    required int sampleRate,
    Duration retryAfter = const Duration(milliseconds: 350),
  }) async {
    final ok = await apply(native, gains: gains, sampleRate: sampleRate);
    if (!ok) return false;
    try {
      final applied = (await native.getProperty('af')).trim();
      final parts = buildChain(gains, sampleRate);
      final expected = parts.isEmpty ? '' : 'lavfi=[${parts.join(',')}]';
      if (expected.isNotEmpty && applied.isEmpty) {
        await Future.delayed(retryAfter);
        return apply(native, gains: gains, sampleRate: sampleRate);
      }
    } catch (_) {}
    return true;
  }
}