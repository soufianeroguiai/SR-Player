import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../l10n/app_localizations.dart';
import '../../models/video_item.dart';
import '../../widgets/video_card.dart';
import '../../widgets/clip_menu.dart';
import '../../widgets/expressive_header.dart';

class VideoSearchDelegate extends SearchDelegate<VideoItem?> {
  final List<VideoItem> videos;
  final Future<void> Function(VideoItem) onOpen;
  final AppLocalizations t;

  VideoSearchDelegate(this.videos, this.onOpen, this.t);

  @override
  String get searchFieldLabel => t.searchHint;

  // حقل البحث ككبسولة مملوءة (نفس شريط البحث في الرئيسية)
  @override
  ThemeData appBarTheme(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    OutlineInputBorder pill() => OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide.none,
        );
    return theme.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 72,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cs.surfaceContainerHigh,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        hintStyle: TextStyle(color: cs.onSurfaceVariant),
        border: pill(),
        enabledBorder: pill(),
        focusedBorder: pill(),
      ),
    );
  }

  @override
  List<Widget> buildActions(BuildContext context) => [
        if (query.isNotEmpty)
          IconButton(icon: const Icon(Symbols.close_rounded), onPressed: () => query = ''),
      ];

  @override
  Widget buildLeading(BuildContext context) =>
      IconButton(icon: const Icon(Symbols.arrow_back_rounded), onPressed: () => close(context, null));

  @override
  Widget buildResults(BuildContext context) => _list(context);

  @override
  Widget buildSuggestions(BuildContext context) => _list(context);

  Widget _list(BuildContext context) {
    final results = query.isEmpty
        ? videos
        : videos.where((v) => v.name.toLowerCase().contains(query.toLowerCase())).toList();
    if (results.isEmpty) {
      return ExpressiveEmpty(icon: Symbols.search_off_rounded, message: t.noResults);
    }
    return ListView.builder(
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      itemCount: results.length,
      itemBuilder: (_, i) => VideoCard(
        video: results[i],
        onTap: () {
          close(context, results[i]);
          onOpen(results[i]);
        },
        onMoreTap: () => showClipOptionsSheet(context, results[i]),
      ),
    );
  }
}