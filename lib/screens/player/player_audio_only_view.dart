import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../l10n/stream_strings.dart';

/// خلفية تُعرض فوق الفيديو أثناء "وضع الصوت فقط".
class PlayerAudioOnlyView extends StatelessWidget {
  final String title;
  const PlayerAudioOnlyView({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    final s = StreamStrings.of(context);
    return Container(
      color: Colors.black,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Symbols.headphones_rounded, size: 88, color: Colors.white24),
          const SizedBox(height: 16),
          Text(title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 16)),
          const SizedBox(height: 8),
          Text(s.audioOnlyHint,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white38, fontSize: 13)),
        ],
      ),
    );
  }
}
