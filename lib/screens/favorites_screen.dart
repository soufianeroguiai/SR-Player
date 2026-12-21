import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../l10n/app_localizations.dart';
import '../l10n/view_strings.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/clip_menu.dart';
import '../widgets/expressive_header.dart';
import '../widgets/video_collection_view.dart';
import '../widgets/view_options_sheet.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  String _sortBy = 'default';
  bool _desc = false;
  late bool _grid;
  late int _cols;

  @override
  void initState() {
    super.initState();
    final s = context.read<SettingsProvider>();
    _grid = s.libraryGridView;
    _cols = s.gridColumns;
  }

  void _showSort() {
    final v = ViewStrings.of(context);
    showSortSheet(
      context,
      title: v.sortTitle,
      fields: [
        SortField('default', v.fieldDefault, Symbols.restart_alt_rounded),
        SortField('name', v.fieldName, Symbols.sort_by_alpha_rounded),
        SortField('date', v.fieldDate, Symbols.calendar_today_rounded),
        SortField('duration', v.fieldDuration, Symbols.timelapse_rounded),
        SortField('size', v.fieldSize, Symbols.data_usage_rounded),
        SortField('type', v.fieldType, Symbols.category_rounded),
      ],
      current: _sortBy,
      desc: _desc,
      onChanged: (by, desc) => setState(() {
        _sortBy = by;
        _desc = desc;
      }),
    );
  }

  void _showView() {
    showViewSheet(
      context,
      title: ViewStrings.of(context).viewTitle,
      grid: _grid,
      columns: _cols,
      showColumns: true,
      onChanged: (g, c) => setState(() {
        _grid = g;
        _cols = c;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final v = ViewStrings.of(context);
    final lib = context.watch<LibraryProvider>();
    final currentVideoPath = context.watch<PlayerProvider>().currentVideo?.path;
    final videos = sortVideos(
      lib.allVideos.where((x) => lib.favoritePaths.contains(x.path)).toList(),
      _sortBy,
      _desc,
    );

    return Scaffold(
      body: Column(
        children: [
          ExpressiveHeader(
            title: t.favoritesTitle,
            actions: [
              if (videos.isNotEmpty)
                ActionCapsule(items: [
                  ActionCapsuleItem(
                    _grid ? Symbols.grid_view_rounded : Symbols.view_list_rounded,
                    v.viewTitle,
                    _showView,
                  ),
                  ActionCapsuleItem(
                      Symbols.sort_rounded, v.sortTitle, _showSort),
                ]),
            ],
          ),
          Expanded(
            child: videos.isEmpty
                ? ExpressiveEmpty(
                    icon: Symbols.favorite_rounded, message: t.noFavoriteVideos)
                : VideoCollectionView(
                    videos: videos,
                    currentPath: currentVideoPath,
                    grid: _grid,
                    columns: _cols,
                    onOpen: (video) {
                      context.read<PlayerProvider>().openVideo(video);
                      Navigator.pop(context);
                    },
                    onMore: (video) => showClipOptionsSheet(context, video),
                  ),
          ),
        ],
      ),
    );
  }
}
