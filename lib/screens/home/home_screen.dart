import 'dart:math' as math;
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:provider/provider.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/video_item.dart';
import '../../providers/library_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/player_provider.dart';
import '../../services/pin_hasher.dart';
import '../../services/trash_service.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/stream_strings.dart';
import '../../widgets/stream_url_dialog.dart';
import '../clip_editor_screen.dart';
import '../subtitle_studio_screen.dart';
import '../folder_files_screen.dart';
import '../settings/settings_screen.dart';
import '../info_screen.dart';
import '../playlist_screen.dart';
import '../smart_rename_sheet.dart';
import '../batch_rename_screen.dart';
import 'home_tabs.dart';
import '../../providers/music_provider.dart';
import '../music/music_tab.dart';
import '../music/music_mini_player.dart';
import 'home_search_delegate.dart';

enum _LibrarySubFilter {
  videos,
  series,
  recent,
  playlist,
  favorites,
  queue,
  privateFile,
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with TickerProviderStateMixin {
  int _currentIndex = 0;

  ({String path, String name})? _openFolder;
  final GlobalKey<FolderFilesScreenState> _folderKey =
      GlobalKey<FolderFilesScreenState>();
  final ValueNotifier<bool> _folderSelecting = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _musicSelecting = ValueNotifier<bool>(false);
  bool _navDragToSettings = false;
  bool _addMenuOpen = false;

  void _openFolderInTab(String path, String name) {
    setState(() {
      _openFolder = (path: path, name: name);
      _currentIndex = 1;
      _addMenuOpen = false;
    });
  }

  void _closeFolder() => setState(() => _openFolder = null);

  Future<void> _openSettings() async {
    setState(() => _addMenuOpen = false);
    final tab = await Navigator.push<int>(
        context, MaterialPageRoute<int>(builder: (_) => const SettingsScreen()));
    if (tab != null && mounted) {
      setState(() {
        _currentIndex = tab;
        _privateFilesUnlocked = false;
      });
    }
  }

  _LibrarySubFilter _subFilter = _LibrarySubFilter.videos;
  bool _musicVisited = false;
  bool _headerCollapsed = false;
  bool _privateFilesUnlocked = false;

  late AnimationController _searchController;
  late Animation<double> _searchAnimation;

  bool _isFabVisible = true;
  Timer? _showFabTimer;
  final Set<VideoItem> _selectedVideos = {};

  List<({String label, IconData active, IconData inactive})> _tabData(
          AppLocalizations t) =>
      [
        (
          label: t.libraryTab,
          active: Icons.video_library_rounded,
          inactive: Icons.video_library_outlined
        ),
        (
          label: t.myFilesTab,
          active: Icons.folder_rounded,
          inactive: Icons.folder_outlined
        ),
        (
          label: t.musicTab,
          active: Icons.music_note_rounded,
          inactive: Icons.music_note_outlined
        ),
      ];

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final videoProvider = context.read<PlayerProvider>();
      final music = context.read<MusicProvider>();
      music.pauseVideo = () => videoProvider.player?.pause();
      music.isVideoPlaying = () => videoProvider.player?.state.playing ?? false;
    });

    _searchController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 200));
    _searchAnimation = Tween<double>(begin: 1.0, end: 0.85).animate(
        CurvedAnimation(parent: _searchController, curve: Curves.easeInOut));

    WidgetsBinding.instance.addPostFrameCallback((_) => _initLibrary());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _showFabTimer?.cancel();
    _folderSelecting.dispose();
    _musicSelecting.dispose();
    super.dispose();
  }

  Future<void> _initLibrary() async {
    final lib = context.read<LibraryProvider>();
    await lib.loadCachedVideos();
    if (!mounted) return;
    await lib.scan();
    await lib.loadRecent();
  }

  Future<void> _refreshLibrary() async {
    await context.read<LibraryProvider>().scan();
    await context.read<LibraryProvider>().loadRecent();
  }

  Future<void> _openPlayer(VideoItem video) async {
    await context.read<LibraryProvider>().addRecent(video.path);
    if (!mounted) return;
    context.read<PlayerProvider>().openVideo(video);
  }

  Future<void> _openStreamDialog() async {
    final url = await showStreamUrlDialog(context);
    if (url == null || !mounted) return;
    final uri = Uri.parse(url);
    context.read<PlayerProvider>().openVideo(VideoItem(
          id: url,
          path: url,
          name: streamDisplayName(uri),
          size: 0,
          modified: DateTime.now(),
          folder: uri.host,
          duration: Duration.zero,
        ));
  }

  Future<void> _openPickedFile() async {
    try {
      final picked = await FilePicker.pickFile(
        type: FileType.video,
      );
      if (picked == null || !mounted) return;
      final path = picked.path;
      if (path == null || path.isEmpty) return;

      final file = File(path);
      if (file.existsSync()) {
        await _openByPath(path);
      } else {
        final byteLength = picked.lengthSync() ?? (await picked.length()) ?? 0;
        if (!mounted) return;
        await _openPlayer(
          VideoItem(
            id: path,
            path: path,
            name: picked.name,
            size: byteLength,
            modified: DateTime.now(),
            folder: '',
            duration: Duration.zero,
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.fileManagerError)),
      );
    }
  }

  void _toggleAddMenu() {
    setState(() => _addMenuOpen = !_addMenuOpen);
  }

  Widget _buildAddFloatingMenu() {
    final cs = Theme.of(context).colorScheme;

    Widget pillAction({
      required String label,
      required IconData icon,
      required VoidCallback onTap,
    }) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: cs.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(14),
            elevation: 2,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                child: Text(
                  label,
                  style: TextStyle(
                    color: cs.onSurface,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Material(
            color: cs.secondaryContainer,
            shape: const CircleBorder(),
            elevation: 2,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: SizedBox(
                width: 48,
                height: 48,
                child: Icon(icon, size: 22, color: cs.onSecondaryContainer),
              ),
            ),
          ),
        ],
      );
    }

    return Positioned.fill(
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _addMenuOpen = false),
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.28),
              ),
            ),
          ),
          Positioned(
            right: 19,
            bottom: 86,
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  pillAction(
                    label: 'Open File',
                    icon: Icons.video_file_rounded,
                    onTap: () {
                      setState(() => _addMenuOpen = false);
                      _openPickedFile();
                    },
                  ),
                  const SizedBox(height: 12),
                  pillAction(
                    label: 'Open Link',
                    icon: Icons.link_rounded,
                    onTap: () {
                      setState(() => _addMenuOpen = false);
                      _openStreamDialog();
                    },
                  ),
                  const SizedBox(height: 14),
                  Material(
                    color: cs.primary,
                    shape: const CircleBorder(),
                    elevation: 4,
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => setState(() => _addMenuOpen = false),
                      child: SizedBox(
                        width: 54,
                        height: 54,
                        child: Icon(Icons.close_rounded,
                            size: 26, color: cs.onPrimary),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openByPath(String path) async {
    if (!File(path).existsSync()) return;
    final stat = File(path).statSync();
    await _openPlayer(VideoItem.fromPath(
        path: path, size: stat.size, modified: stat.modified));
  }

  void _handleDismissContinueWatching(VideoItem video) {
    final lib = context.read<LibraryProvider>();
    lib.recentPaths.remove(video.path);
    lib.notifyListeners();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Removed "${video.name}" from Continue watching'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => lib.addRecent(video.path),
        ),
      ),
    );
  }

  void _handleDismissVideo(VideoItem video) {
    final t = AppLocalizations.of(context)!;
    final lib = context.read<LibraryProvider>();
    lib.hideVideo(video.path);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(t.hideFilesToast(1)),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => lib.unhideVideo(video.path),
        ),
      ),
    );
  }

  void _handleFavoriteSwipe(VideoItem video) {
    final t = AppLocalizations.of(context)!;
    final lib = context.read<LibraryProvider>();
    final wasFav = lib.isFavorite(video.path);
    lib.toggleFavorite(video.path);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          wasFav
              ? '${t.removeFromFavorites}: ${video.name}'
              : '${t.addToFavorites}: ${video.name}',
        ),
      ),
    );
  }

  void _setSubFilter(_LibrarySubFilter filter) {
    if (filter == _LibrarySubFilter.privateFile) {
      _onPrivateChipTapped();
      return;
    }
    setState(() {
      if (_subFilter == _LibrarySubFilter.privateFile &&
          filter != _LibrarySubFilter.privateFile) {
        _privateFilesUnlocked = false;
      }
      _subFilter = filter;
    });
  }

  Future<void> _onPrivateChipTapped() async {
    if (_subFilter == _LibrarySubFilter.privateFile &&
        _privateFilesUnlocked) {
      return;
    }
    final settings = context.read<SettingsProvider>();

    if (!settings.hasPrivateFilesPin) {
      await _showSetPinDialog();
      return;
    }

    final unlocked = await _showVerifyPinDialog();
    if (!unlocked || !mounted) return;
    setState(() {
      _privateFilesUnlocked = true;
      _subFilter = _LibrarySubFilter.privateFile;
    });
  }

  Future<void> _showSetPinDialog() async {
    final t = AppLocalizations.of(context)!;
    final settings = context.read<SettingsProvider>();
    final pin = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _SetPinDialog(t: t),
    );
    if (pin == null) return;
    final salt = PinHasher.generateSalt();
    final hash = PinHasher.hashPin(pin, salt);
    settings.setPrivateFilesPin(hash, salt);
    if (!mounted) return;
    setState(() {
      _privateFilesUnlocked = true;
      _subFilter = _LibrarySubFilter.privateFile;
    });
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(t.pinSetSuccess)));
  }

  Future<bool> _showVerifyPinDialog() async {
    final t = AppLocalizations.of(context)!;
    final settings = context.read<SettingsProvider>();
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => _VerifyPinDialog(
        t: t,
        hash: settings.privateFilesPinHash!,
        salt: settings.privateFilesPinSalt!,
      ),
    );
    return ok == true;
  }

  void _lockPrivateFiles() {
    setState(() {
      _privateFilesUnlocked = false;
      _subFilter = _LibrarySubFilter.videos;
    });
  }

  Future<void> _openSearch(LibraryProvider lib, AppLocalizations t) async {
    await _searchController.forward();
    await _searchController.reverse();
    if (!mounted) return;
    showSearch(
      context: context,
      delegate: VideoSearchDelegate(lib.videos, _openPlayer, t),
    );
  }

  List<VideoItem> _sorted(List<VideoItem> list) {
    final s = context.read<SettingsProvider>();
    final sorted = List<VideoItem>.from(list);
    switch (s.sortBy) {
      case 'name':
        sorted.sort((a, b) => a.name.compareTo(b.name));
      case 'size':
        sorted.sort((a, b) => a.size.compareTo(b.size));
      case 'duration':
        sorted.sort((a, b) => a.duration.compareTo(b.duration));
      default:
        sorted.sort((a, b) => a.modified.compareTo(b.modified));
    }
    return s.sortDesc ? sorted.reversed.toList() : sorted;
  }

  void _showFoldersSortSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Consumer<SettingsProvider>(
        builder: (ctx, s, _) {
          final cs = Theme.of(ctx).colorScheme;
          final st = StreamStrings.of(ctx);
          final isGrid = s.foldersGridView;

          Widget fieldTile({
            required String keyVal,
            required String title,
            required IconData icon,
          }) {
            final selected = s.foldersSortBy == keyVal;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: selected
                    ? cs.primaryContainer
                    : cs.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: Icon(
                    icon,
                    color:
                        selected ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                  ),
                  title: Text(
                    title,
                    style: TextStyle(
                      color: selected ? cs.onPrimaryContainer : cs.onSurface,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                  trailing: Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color:
                        selected ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                  ),
                  onTap: () {
                    s.setFoldersSort(keyVal, s.foldersSortDesc);
                    Navigator.pop(ctx);
                  },
                ),
              ),
            );
          }

          return SafeArea(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Material(
                            color: cs.primaryContainer,
                            borderRadius: BorderRadius.circular(22),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => s.setFoldersSort(
                                  s.foldersSortBy, !s.foldersSortDesc),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 12),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: cs.primary,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        s.foldersSortDesc
                                            ? Icons.arrow_downward_rounded
                                            : Icons.arrow_upward_rounded,
                                        color: cs.onPrimary,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Order',
                                            style: TextStyle(
                                              color: cs.onPrimaryContainer
                                                  .withValues(alpha: 0.8),
                                              fontSize: 12,
                                            ),
                                          ),
                                          Text(
                                            s.foldersSortDesc
                                                ? 'Descending'
                                                : 'Ascending',
                                            style: TextStyle(
                                              color: cs.onPrimaryContainer,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Material(
                          color: cs.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(22),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => s.setFoldersGridView(!isGrid),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isGrid
                                        ? Icons.view_list_rounded
                                        : Icons.grid_view_rounded,
                                    color: cs.primary,
                                    size: 24,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    isGrid ? 'List' : 'Grid',
                                    style: TextStyle(
                                      color: cs.onSurface,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    fieldTile(
                      keyVal: 'name',
                      title: st.sortByName,
                      icon: Icons.sort_by_alpha_rounded,
                    ),
                    fieldTile(
                      keyVal: 'count',
                      title: st.sortByCount,
                      icon: Icons.video_library_rounded,
                    ),
                    fieldTile(
                      keyVal: 'size',
                      title: st.sortBySize,
                      icon: Icons.data_usage_rounded,
                    ),
                    fieldTile(
                      keyVal: 'date',
                      title: st.sortByDate,
                      icon: Icons.calendar_today_rounded,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showSortModal() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Consumer<SettingsProvider>(
        builder: (ctx, s, _) {
          final cs = Theme.of(ctx).colorScheme;
          final isGrid = s.libraryGridView;

          Widget sortOptionTile({
            required String title,
            required IconData icon,
            required bool selected,
            required VoidCallback onTap,
          }) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: selected
                    ? cs.primaryContainer
                    : cs.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: Icon(
                    icon,
                    color:
                        selected ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                  ),
                  title: Text(
                    title,
                    style: TextStyle(
                      color: selected ? cs.onPrimaryContainer : cs.onSurface,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                  trailing: Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color:
                        selected ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                  ),
                  onTap: () {
                    onTap();
                    Navigator.pop(ctx);
                  },
                ),
              ),
            );
          }

          return SafeArea(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Material(
                            color: cs.primaryContainer,
                            borderRadius: BorderRadius.circular(22),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => s.setSortDesc(!s.sortDesc),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 12),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: cs.primary,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        s.sortDesc
                                            ? Icons.arrow_downward_rounded
                                            : Icons.arrow_upward_rounded,
                                        color: cs.onPrimary,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Order',
                                            style: TextStyle(
                                              color: cs.onPrimaryContainer
                                                  .withValues(alpha: 0.8),
                                              fontSize: 12,
                                            ),
                                          ),
                                          Text(
                                            s.sortDesc
                                                ? 'Descending'
                                                : 'Ascending',
                                            style: TextStyle(
                                              color: cs.onPrimaryContainer,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Material(
                          color: cs.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(22),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => s.setLibraryGridView(!isGrid),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isGrid
                                        ? Icons.view_list_rounded
                                        : Icons.grid_view_rounded,
                                    color: cs.primary,
                                    size: 24,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    isGrid ? 'List' : 'Grid',
                                    style: TextStyle(
                                      color: cs.onSurface,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    sortOptionTile(
                      title: 'Name',
                      icon: Icons.sort_by_alpha_rounded,
                      selected: s.sortBy == 'name',
                      onTap: () => s.setSortBy('name'),
                    ),
                    sortOptionTile(
                      title: 'Date',
                      icon: Icons.calendar_today_rounded,
                      selected: s.sortBy == 'date',
                      onTap: () => s.setSortBy('date'),
                    ),
                    sortOptionTile(
                      title: 'Length',
                      icon: Icons.timelapse_rounded,
                      selected: s.sortBy == 'duration',
                      onTap: () => s.setSortBy('duration'),
                    ),
                    sortOptionTile(
                      title: 'Size',
                      icon: Icons.data_usage_rounded,
                      selected: s.sortBy == 'size',
                      onTap: () => s.setSortBy('size'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _toggleSelection(VideoItem video) {
    setState(() {
      if (_selectedVideos.contains(video)) {
        _selectedVideos.remove(video);
      } else {
        _selectedVideos.add(video);
      }
    });
  }

  void _toggleSelectAll(List<VideoItem> availableVideos) {
    if (availableVideos.isEmpty) return;
    final allSelected =
        availableVideos.every((v) => _selectedVideos.contains(v));
    setState(() {
      if (allSelected) {
        _selectedVideos.clear();
      } else {
        _selectedVideos
          ..clear()
          ..addAll(availableVideos);
      }
    });
  }

  PreferredSizeWidget _buildSelectionAppBar(List<VideoItem> availableVideos) {
    final t = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final selectedCount = _selectedVideos.length;
    final allSelected = availableVideos.isNotEmpty &&
        availableVideos.every((v) => _selectedVideos.contains(v));

    return AppBar(
      backgroundColor: cs.primaryContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      leading: IconButton(
        icon: Icon(Icons.close_rounded, color: cs.onPrimaryContainer),
        onPressed: () => setState(() => _selectedVideos.clear()),
      ),
      title: Text(
        t.selectedCount(selectedCount, availableVideos.length),
        style: TextStyle(
          color: cs.onPrimaryContainer,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
      actions: [
        IconButton(
          tooltip: allSelected ? 'إلغاء تحديد الكل' : 'تحديد الكل',
          icon: Icon(
            allSelected
                ? Symbols.deselect_rounded
                : Symbols.select_all_rounded,
            color: cs.onPrimaryContainer,
          ),
          onPressed: () => _toggleSelectAll(availableVideos),
        ),
      ],
    );
  }

  Widget _buildSelectionBottomBar() {
    final cs = Theme.of(context).colorScheme;
    final lib = context.read<LibraryProvider>();
    final selectedList = _selectedVideos.toList();
    final allFav =
        selectedList.isNotEmpty && selectedList.every((v) => lib.isFavorite(v.path));

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
        child: Material(
          color: cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(28),
          elevation: 3,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _selectionBarItem(
                  cs: cs,
                  icon: Symbols.playlist_add_rounded,
                  label: 'Playlist',
                  onTap: () {
                    final targets = _selectedVideos.toList();
                    setState(() => _selectedVideos.clear());
                    _showAddManyToPlaylistSheet(targets);
                  },
                ),
                _selectionBarItem(
                  cs: cs,
                  icon: allFav
                      ? Symbols.favorite_rounded
                      : Symbols.favorite_border_rounded,
                  label: 'Favorites',
                  active: allFav,
                  onTap: () async {
                    final targets = _selectedVideos.toList();
                    setState(() => _selectedVideos.clear());
                    final makeFav = !targets.every((v) => lib.isFavorite(v.path));
                    for (final v in targets) {
                      final currentlyFav = lib.isFavorite(v.path);
                      if (makeFav != currentlyFav) {
                        await lib.toggleFavorite(v.path);
                      }
                    }
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          makeFav
                              ? 'تمت إضافة ${targets.length} إلى المفضلة'
                              : 'تمت إزالة ${targets.length} من المفضلة',
                        ),
                      ),
                    );
                  },
                ),
                _selectionBarItem(
                  cs: cs,
                  icon: Symbols.drive_file_rename_outline_rounded,
                  label: 'Rename',
                  onTap: () {
                    final targets = _selectedVideos.toList();
                    setState(() => _selectedVideos.clear());
                    if (targets.length == 1) {
                      _renameSingleWithSmartSheet(targets.first);
                    } else if (targets.length >= 2) {
                      _openBatchRenameScreen(targets);
                    }
                  },
                ),
                _selectionBarItem(
                  cs: cs,
                  icon: Symbols.more_horiz_rounded,
                  label: 'More',
                  onTap: () {
                    final targets = _selectedVideos.toList();
                    _showSelectionMoreSheet(targets);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _selectionBarItem({
    required ColorScheme cs,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool active = false,
  }) {
    final fg = active ? cs.primary : cs.onSurface;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: fg, size: 22),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: 11.5,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSelectionMoreSheet(List<VideoItem> targets) {
    if (targets.isEmpty) return;
    final cs = Theme.of(context).colorScheme;
    final isSingle = targets.length == 1;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Symbols.share_rounded),
                title: const Text('Share'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _selectedVideos.clear());
                  Share.shareXFiles(
                    targets.map((v) => XFile(v.path)).toList(),
                    subject: isSingle ? targets.first.name : null,
                  );
                },
              ),
              ListTile(
                leading: const Icon(Symbols.drive_file_move_rounded),
                title: const Text('Move'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _selectedVideos.clear());
                  _transferVideosDialog(targets, move: true);
                },
              ),
              ListTile(
                leading: const Icon(Symbols.file_copy_rounded),
                title: const Text('Copy'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _selectedVideos.clear());
                  _transferVideosDialog(targets, move: false);
                },
              ),
              ListTile(
                leading: Icon(Symbols.delete_rounded, color: cs.error),
                title: Text('Delete', style: TextStyle(color: cs.error)),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _selectedVideos.clear());
                  _confirmDeleteMultiple(targets);
                },
              ),
              if (isSingle)
                ListTile(
                  leading: const Icon(Symbols.info_rounded),
                  title: const Text('File Information'),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => _selectedVideos.clear());
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => InfoScreen(video: targets.first),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _transferVideosDialog(List<VideoItem> videos,
      {required bool move}) async {
    if (videos.isEmpty) return;
    final lib = context.read<LibraryProvider>();
    final folders = <String>{};
    for (final v in lib.allVideos) {
      final lastSlash = v.path.lastIndexOf('/');
      if (lastSlash > 0) folders.add(v.path.substring(0, lastSlash));
    }
    final folderList = folders.toList()..sort();
    final customCtrl = TextEditingController(
      text: folderList.isNotEmpty ? folderList.first : '',
    );

    final targetDir = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(move ? 'نقل الملفات إلى مجلد' : 'نسخ الملفات إلى مجلد'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: customCtrl,
                decoration: const InputDecoration(
                  labelText: 'مسار المجلد الهدف',
                  isDense: true,
                ),
              ),
              if (folderList.isNotEmpty) ...[
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 180),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: folderList.length,
                    itemBuilder: (_, i) {
                      final dirPath = folderList[i];
                      return ListTile(
                        dense: true,
                        leading: const Icon(Symbols.folder_rounded, size: 18),
                        title: Text(
                          dirPath,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                        onTap: () => Navigator.pop(ctx, dirPath),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, customCtrl.text.trim()),
            child: Text(move ? 'نقل' : 'نسخ'),
          ),
        ],
      ),
    );
    customCtrl.dispose();

    if (targetDir == null || targetDir.isEmpty || !mounted) return;
    final destDir = Directory(targetDir);
    if (!await destDir.exists()) {
      try {
        await destDir.create(recursive: true);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر إنشاء المجلد الهدف: $e')),
        );
        return;
      }
    }

    var okCount = 0;
    var failCount = 0;
    for (final v in videos) {
      final src = File(v.path);
      if (!await src.exists()) {
        failCount++;
        continue;
      }
      final fileName = v.name.isNotEmpty ? v.name : v.path.split('/').last;
      final destPath = '${destDir.path}/$fileName';
      if (destPath == v.path) {
        okCount++;
        continue;
      }
      if (await File(destPath).exists()) {
        failCount++;
        continue;
      }
      try {
        if (move) {
          await src.rename(destPath);
          await lib.migratePath(v.path, destPath);
        } else {
          await src.copy(destPath);
        }
        okCount++;
      } catch (_) {
        failCount++;
      }
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          move
              ? 'تم نقل $okCount ملف (فشل: $failCount)'
              : 'تم نسخ $okCount ملف (فشل: $failCount)',
        ),
      ),
    );
  }

  void _showAddManyToPlaylistSheet(List<VideoItem> videos) {
    if (videos.isEmpty) return;
    if (videos.length == 1) {
      _showAddToPlaylistSheet(videos.first);
      return;
    }
    final t = AppLocalizations.of(context)!;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Consumer<LibraryProvider>(
          builder: (context, lib, _) {
            final playlists = lib.playlists;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Text(
                    '${t.addToPlaylistSheetTitle} (${videos.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (playlists.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(t.noPlaylistsYetMessage),
                  )
                else
                  ...playlists.map((pl) {
                    return ListTile(
                      leading: const Icon(Icons.playlist_play_rounded),
                      title: Text(pl.name),
                      subtitle: Text(t.fileCount(pl.videoPaths.length)),
                      onTap: () async {
                        for (final v in videos) {
                          await lib.addToPlaylist(pl.id, v.path);
                        }
                        if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                                'تمت إضافة ${videos.length} ملف إلى "${pl.name}"'),
                          ),
                        );
                      },
                    );
                  }),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _renameSingleWithSmartSheet(VideoItem video) async {
    final updated = await showSmartRenameSheet(context, video: video);
    if (!mounted || updated == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تمت إعادة التسمية إلى: ${updated.name}')),
    );
  }

  Future<void> _openBatchRenameScreen(List<VideoItem> videos) async {
    if (videos.length < 2) {
      if (videos.length == 1) _renameSingleWithSmartSheet(videos.first);
      return;
    }
    final result = await Navigator.push<List<VideoItem>>(
      context,
      MaterialPageRoute(
        builder: (_) => BatchRenameScreen(videos: videos),
      ),
    );
    if (!mounted || result == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم تحديث الأسماء والمكتبة بنجاح.')),
    );
  }

  void _confirmDeleteMultiple(List<VideoItem> videos) {
    if (videos.isEmpty) return;
    final t = AppLocalizations.of(context)!;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.deleteFilesTitle),
        content: Text(t.deleteFilesConfirm(videos.length)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(t.cancel)),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final moved = await TrashService.instance.moveManyToTrash(videos);
              if (!mounted) return;
              await context.read<LibraryProvider>().scan();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(t.trashMovedMultiple(moved.length)),
                  action: SnackBarAction(
                    label: t.undo,
                    onPressed: () async {
                      for (final item in moved) {
                        await TrashService.instance.restoreItem(item);
                      }
                      if (!mounted) return;
                      context.read<LibraryProvider>().scan();
                    },
                  ),
                ),
              );
            },
            child: Text(t.delete, style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingNavBar() {
    final t = AppLocalizations.of(context)!;
    final tabs = _tabData(t);
    final cs = Theme.of(context).colorScheme;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final showFab =
        _isFabVisible && _selectedVideos.isEmpty && _currentIndex != 2;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const MusicMiniPlayer(),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 64,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(32),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final total = constraints.maxWidth;
                              final selectedWidth =
                                  math.max(total * 0.34, 92.0);
                              final otherWidth =
                                  (total - selectedWidth) / (tabs.length - 1);
                              double widthOf(int i) =>
                                  i == _currentIndex
                                      ? selectedWidth
                                      : otherWidth;

                              int indexAt(double dx) {
                                final x = rtl ? total - dx : dx;
                                var acc = 0.0;
                                for (var i = 0; i < tabs.length; i++) {
                                  acc += widthOf(i);
                                  if (x < acc) return i;
                                }
                                return tabs.length - 1;
                              }

                              return GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onHorizontalDragEnd: (_) {
                                  if (_navDragToSettings) {
                                    setState(() => _navDragToSettings = false);
                                    _openSettings();
                                  }
                                },
                                onHorizontalDragCancel: () {
                                  if (_navDragToSettings) {
                                    setState(() => _navDragToSettings = false);
                                  }
                                },
                                onHorizontalDragUpdate: (d) {
                                  final dx = d.localPosition.dx;
                                  final beyond =
                                      rtl ? dx < -4 : dx > total + 4;
                                  if (beyond != _navDragToSettings) {
                                    setState(() => _navDragToSettings = beyond);
                                  }
                                  if (beyond) return;
                                  final i = indexAt(dx.clamp(0.0, total));
                                  if (i != _currentIndex) {
                                    setState(() {
                                      _currentIndex = i;
                                      _privateFilesUnlocked = false;
                                    });
                                  }
                                },
                                child: Row(
                                  children:
                                      List.generate(tabs.length, (index) {
                                    final tab = tabs[index];
                                    final active = _currentIndex == index;
                                    return GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => setState(() {
                                        if (index == 1 && _currentIndex == 1) {
                                          _openFolder = null;
                                        }
                                        _currentIndex = index;
                                        _privateFilesUnlocked = false;
                                      }),
                                      child: AnimatedContainer(
                                        duration: const Duration(
                                            milliseconds: 260),
                                        curve: Curves.easeOutCubic,
                                        width: widthOf(index),
                                        height: 48,
                                        decoration: BoxDecoration(
                                          color: active
                                              ? cs.primary
                                              : Colors.transparent,
                                          borderRadius:
                                              BorderRadius.circular(24),
                                        ),
                                        alignment: Alignment.center,
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: active
                                              ? Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(tab.active,
                                                        size: 21,
                                                        color: cs.onPrimary),
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      tab.label,
                                                      style: TextStyle(
                                                        fontSize: 12.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: cs.onPrimary,
                                                      ),
                                                    ),
                                                  ],
                                                )
                                              : Icon(tab.inactive,
                                                  size: 23,
                                                  color: cs.onSurfaceVariant),
                                        ),
                                      ),
                                    );
                                  }),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 4),
                        InkWell(
                          borderRadius: BorderRadius.circular(24),
                          onTap: _openSettings,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            width: 44,
                            height: 48,
                            decoration: BoxDecoration(
                              color: _navDragToSettings
                                  ? cs.primaryContainer
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Icon(Icons.settings_rounded,
                                size: 22,
                                color: _navDragToSettings
                                    ? cs.onPrimaryContainer
                                    : cs.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: showFab
                      ? Padding(
                          padding:
                              const EdgeInsetsDirectional.only(start: 8),
                          child: Material(
                            color: cs.tertiary,
                            borderRadius: BorderRadius.circular(20),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: _toggleAddMenu,
                              child: SizedBox(
                                width: 54,
                                height: 54,
                                child: Icon(
                                  _addMenuOpen
                                      ? Icons.close_rounded
                                      : Icons.add_rounded,
                                  size: 30,
                                  color: cs.onTertiary,
                                ),
                              ),
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _headerRoundBtn(ColorScheme cs, IconData icon, VoidCallback onTap,
      {Key? key, bool active = false, String? tooltip}) {
    return Tooltip(
      message: tooltip ?? '',
      child: Material(
        key: key,
        color: active ? cs.primaryContainer : cs.surfaceContainerHigh,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 46,
            height: 46,
            child: Icon(icon,
                size: 21,
                color: active ? cs.onPrimaryContainer : cs.onSurface),
          ),
        ),
      ),
    );
  }

  Widget _topActionCapsule(
    ColorScheme cs,
    AppLocalizations t,
    LibraryProvider lib,
    SettingsProvider settings,
  ) {
    final isGrid = _currentIndex == 0
        ? settings.libraryGridView
        : settings.foldersGridView;

    void toggleGrid() {
      if (_currentIndex == 0) {
        settings.setLibraryGridView(!isGrid);
      } else {
        settings.setFoldersGridView(!isGrid);
      }
    }

    Widget squircleTile({
      required IconData icon,
      required String tooltip,
      required VoidCallback onTap,
      required bool isFirst,
      required bool isLast,
    }) {
      const double outerR = 16;
      const double innerR = 7;
      final radius = BorderRadius.horizontal(
        left: Radius.circular(isFirst ? outerR : innerR),
        right: Radius.circular(isLast ? outerR : innerR),
      );

      return Tooltip(
        message: tooltip,
        child: Material(
          color: cs.surfaceContainerHigh,
          shape: RoundedRectangleBorder(borderRadius: radius),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: Icon(icon, size: 20, color: cs.onSurface),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        squircleTile(
          icon: Icons.search_rounded,
          tooltip: t.searchVideosHint,
          isFirst: true,
          isLast: false,
          onTap: () => _openSearch(lib, t),
        ),
        const SizedBox(width: 3),
        squircleTile(
          icon: isGrid ? Icons.view_list_rounded : Icons.grid_view_rounded,
          tooltip: isGrid ? 'List view' : 'Grid view',
          isFirst: false,
          isLast: false,
          onTap: toggleGrid,
        ),
        const SizedBox(width: 3),
        squircleTile(
          icon: Icons.sort_rounded,
          tooltip: 'Sort',
          isFirst: false,
          isLast: true,
          onTap: _currentIndex == 1
              ? _showFoldersSortSheet
              : _showSortModal,
        ),
      ],
    );
  }

  Widget _filterChip(
      ColorScheme cs, String label, bool selected, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 15),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? cs.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(selected ? 11 : 18),
          border: Border.all(
              color: selected ? Colors.transparent : cs.outlineVariant),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? cs.onPrimary : cs.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _buildExpressiveHeader(ColorScheme cs, AppLocalizations t,
      LibraryProvider lib, SettingsProvider settings) {
    final titles = [t.libraryTab, t.myFilesTab, t.musicTab];
    final title =
        _currentIndex < titles.length ? titles[_currentIndex] : t.appTitle;
    final showChips = _currentIndex == 0;
    final inPrivateMode = _subFilter == _LibrarySubFilter.privateFile &&
        _privateFilesUnlocked;
    final hideTopBar = _headerCollapsed && !inPrivateMode;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, hideTopBar ? 4 : 8, 16, 4),
        child: Column(
          children: [
            ClipRect(
              child: AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: hideTopBar
                    ? const SizedBox(width: double.infinity, height: 0)
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 180),
                          opacity: hideTopBar ? 0.0 : 1.0,
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: cs.onSurface,
                                    fontSize: 30,
                                    fontWeight: FontWeight.w500,
                                    height: 1.1,
                                  ),
                                ),
                              ),
                              if (inPrivateMode)
                                Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                      end: 8),
                                  child: _headerRoundBtn(
                                    cs,
                                    Icons.lock_rounded,
                                    _lockPrivateFiles,
                                    tooltip: t.privateFilesTitle,
                                    active: true,
                                  ),
                                ),
                              if (_currentIndex != 2 && !inPrivateMode)
                                _topActionCapsule(cs, t, lib, settings),
                            ],
                          ),
                        ),
                      ),
              ),
            ),
            if (showChips && !inPrivateMode) ...[
              SizedBox(height: hideTopBar ? 2 : 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _filterChip(
                        cs,
                        t.videosTab,
                        _subFilter == _LibrarySubFilter.videos,
                        () => _setSubFilter(_LibrarySubFilter.videos)),
                    const SizedBox(width: 8),
                    _filterChip(
                        cs,
                        t.seriesTab,
                        _subFilter == _LibrarySubFilter.series,
                        () => _setSubFilter(_LibrarySubFilter.series)),
                    const SizedBox(width: 8),
                    _filterChip(
                        cs,
                        'Recent',
                        _subFilter == _LibrarySubFilter.recent,
                        () => _setSubFilter(_LibrarySubFilter.recent)),
                    const SizedBox(width: 8),
                    _filterChip(
                        cs,
                        'Playlist',
                        _subFilter == _LibrarySubFilter.playlist,
                        () => _setSubFilter(_LibrarySubFilter.playlist)),
                    const SizedBox(width: 8),
                    _filterChip(
                        cs,
                        t.favoritesLabel,
                        _subFilter == _LibrarySubFilter.favorites,
                        () => _setSubFilter(_LibrarySubFilter.favorites)),
                    const SizedBox(width: 8),
                    _filterChip(
                        cs,
                        'Queue',
                        _subFilter == _LibrarySubFilter.queue,
                        () => _setSubFilter(_LibrarySubFilter.queue)),
                    const SizedBox(width: 8),
                    _filterChip(
                        cs,
                        t.privateFilesTitle,
                        _subFilter == _LibrarySubFilter.privateFile &&
                            _privateFilesUnlocked,
                        _onPrivateChipTapped),
                  ],
                ),
              ),
            ],
            if (inPrivateMode) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  _filterChip(cs, t.privateFilesTitle, true,
                      _onPrivateChipTapped),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildLockedPrivateFiles(ColorScheme cs, AppLocalizations t) {
    final settings = context.read<SettingsProvider>();
    final hasPin = settings.hasPrivateFilesPin;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: cs.secondaryContainer,
                borderRadius: BorderRadius.circular(32),
              ),
              child: Icon(Icons.lock_rounded,
                  size: 46, color: cs.onSecondaryContainer),
            ),
            const SizedBox(height: 20),
            Text(
              t.privateFilesLocked,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: cs.onSurfaceVariant,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: hasPin
                  ? () async {
                      final unlocked = await _showVerifyPinDialog();
                      if (unlocked && mounted) {
                        setState(() {
                          _privateFilesUnlocked = true;
                          _subFilter = _LibrarySubFilter.privateFile;
                        });
                      }
                    }
                  : _showSetPinDialog,
              icon: Icon(hasPin
                  ? Icons.lock_open_rounded
                  : Icons.password_rounded),
              label: Text(hasPin ? t.unlockButton : t.setPinButton),
              style: FilledButton.styleFrom(
                minimumSize: const Size(200, 48),
                shape: const StadiumBorder(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubFilterContent(
      LibraryProvider lib, SettingsProvider settings, AppLocalizations t) {
    final cs = Theme.of(context).colorScheme;

    switch (_subFilter) {
      case _LibrarySubFilter.privateFile:
        if (!_privateFilesUnlocked) {
          return _buildLockedPrivateFiles(cs, t);
        }
        final hiddenVideos = lib.allVideos
            .where((v) => lib.hiddenPaths.contains(v.path))
            .toList();
        if (hiddenVideos.isEmpty) {
          return EmptyState(t.privateFilesNoFiles, Symbols.lock_rounded, t);
        }
        return LibraryTab(
          videos: _sorted(hiddenVideos),
          gridView: settings.libraryGridView,
          onOpen: _openPlayer,
          onMore: _buildVideoOptionsSheet,
          loading: false,
          selectedVideos: _selectedVideos,
          onSelectionToggle: _toggleSelection,
          t: t,
          seriesView: false,
          onSeriesViewChanged: (_) {},
        );

      case _LibrarySubFilter.playlist:
        final playlists = lib.playlists;
        return ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
          children: [
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading: const Icon(Symbols.playlist_add_rounded),
                title: Text(t.createNewPlaylistOption),
                onTap: () => _createPlaylistDialog(),
              ),
            ),
            if (playlists.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 32),
                child: EmptyState(
                    t.noPlaylistsYetMessage, Symbols.queue_music_rounded, t),
              )
            else
              ...playlists.map((pl) {
                final videos = pl.videoPaths
                    .map((p) => lib.allVideos
                        .where((v) => v.path == p)
                        .firstOrNull)
                    .whereType<VideoItem>()
                    .toList();
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: cs.primaryContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Symbols.queue_music_rounded,
                          color: cs.onPrimaryContainer),
                    ),
                    title: Text(pl.name,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(t.fileCount(videos.length)),
                    trailing: const Icon(Symbols.chevron_right_rounded),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PlaylistScreen(playlistId: pl.id),
                        ),
                      );
                    },
                  ),
                );
              }),
          ],
        );

      case _LibrarySubFilter.recent:
        return RecentTab(
          paths: lib.recentPaths,
          all: lib.videos,
          gridView: settings.recentGridView,
          onOpen: _openByPath,
          onClear: lib.clearRecent,
          selectedVideos: _selectedVideos,
          onSelectionToggle: _toggleSelection,
          t: t,
        );

      case _LibrarySubFilter.queue:
        final current = context.watch<PlayerProvider>().currentVideo;
        final queueVideos = current != null
            ? _sorted(
                lib.videos.where((v) => v.folder == current.folder).toList())
            : _sorted(lib.recentPaths
                .map((p) => lib.videos.where((v) => v.path == p).firstOrNull)
                .whereType<VideoItem>()
                .toList());
        if (queueVideos.isEmpty) {
          return EmptyState(
              'Queue is empty', Symbols.playlist_play_rounded, t);
        }
        return LibraryTab(
          videos: queueVideos,
          gridView: settings.libraryGridView,
          onOpen: _openPlayer,
          onMore: _buildVideoOptionsSheet,
          onDismiss: _handleDismissVideo,
          onFavoriteSwipe: _handleFavoriteSwipe,
          loading: false,
          selectedVideos: _selectedVideos,
          onSelectionToggle: _toggleSelection,
          t: t,
          seriesView: false,
          onSeriesViewChanged: (_) {},
        );

      case _LibrarySubFilter.videos:
      case _LibrarySubFilter.series:
      case _LibrarySubFilter.favorites:
        final filteredVideos = _subFilter == _LibrarySubFilter.favorites
            ? lib.videos.where((v) => lib.isFavorite(v.path)).toList()
            : lib.videos;
        return LibraryTab(
          videos: _sorted(filteredVideos),
          gridView: settings.libraryGridView,
          onOpen: _openPlayer,
          onMore: _buildVideoOptionsSheet,
          onDismiss: _handleDismissVideo,
          onFavoriteSwipe: _handleFavoriteSwipe,
          onDismissContinueWatching: _handleDismissContinueWatching,
          loading: lib.loading,
          selectedVideos: _selectedVideos,
          onSelectionToggle: _toggleSelection,
          t: t,
          errorType: lib.errorType,
          onRetry: _refreshLibrary,
          seriesView: _subFilter == _LibrarySubFilter.series,
          onSeriesViewChanged: (value) => setState(() {
            _subFilter = value
                ? _LibrarySubFilter.series
                : _LibrarySubFilter.videos;
          }),
        );
    }
  }

  void _onScrollUpdate(Offset delta) {
    if (_selectedVideos.isNotEmpty) return;
    if (delta.dx.abs() > delta.dy.abs() * 1.35) return;
    final dy = delta.dy;
    if (dy < -4) {
      if (_isFabVisible || !_headerCollapsed || _addMenuOpen) {
        setState(() {
          _isFabVisible = false;
          _headerCollapsed = true;
          _addMenuOpen = false;
        });
      }
    } else if (dy > 4) {
      if (!_isFabVisible || _headerCollapsed) {
        setState(() {
          _isFabVisible = true;
          _headerCollapsed = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final settings = context.watch<SettingsProvider>();
    final lib = context.watch<LibraryProvider>();
    final bool isSelectionMode = _selectedVideos.isNotEmpty;
    final bool showingFolder = _openFolder != null && _currentIndex == 1;

    if (_currentIndex == 2) _musicVisited = true;
    return PopScope(
      canPop: !_addMenuOpen && !isSelectionMode && !showingFolder,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_addMenuOpen) {
          setState(() => _addMenuOpen = false);
        } else if (isSelectionMode) {
          setState(() => _selectedVideos.clear());
        } else if (showingFolder) {
          if (_folderKey.currentState?.hasSelection ?? false) {
            _folderKey.currentState?.clearSelection();
          } else {
            _closeFolder();
          }
        }
      },
      child: Scaffold(
        extendBody: true,
        appBar: isSelectionMode ? _buildSelectionAppBar(lib.videos) : null,
        body: Stack(
          children: [
            Column(children: [
              if (!isSelectionMode && !showingFolder)
                ValueListenableBuilder<bool>(
                  valueListenable: _musicSelecting,
                  builder: (_, musicSel, __) => _currentIndex == 2
                      ? const SizedBox.shrink()
                      : _buildExpressiveHeader(cs, t, lib, settings),
                ),
              Expanded(
                  child: Padding(
                padding: EdgeInsets.only(
                    bottom:
                        context.watch<MusicProvider>().current != null ? 88 : 0),
                child: NotificationListener<ScrollUpdateNotification>(
                  onNotification: (notification) {
                    if (notification.dragDetails != null) {
                      _onScrollUpdate(notification.dragDetails!.delta);
                    }
                    return false;
                  },
                  child: IndexedStack(
                    index: _currentIndex,
                    children: [
                      RefreshIndicator(
                        onRefresh: _refreshLibrary,
                        child: _buildSubFilterContent(lib, settings, t),
                      ),
                      _openFolder != null
                          ? FolderFilesScreen(
                              key: _folderKey,
                              folderPath: _openFolder!.path,
                              folderName: _openFolder!.name,
                              selectionNotifier: _folderSelecting,
                              onClose: _closeFolder,
                              onVideoMore: _buildVideoOptionsSheet,
                              onAddToPlaylist: (l) =>
                                  _showAddManyToPlaylistSheet(l),
                              onRename: (l) => _openBatchRenameScreen(l),
                              onTransfer: (l, {required bool move}) =>
                                  _transferVideosDialog(l, move: move),
                            )
                          : _buildFoldersTab(lib, settings, t),
                      _musicVisited
                          ? MusicTab(selectionNotifier: _musicSelecting)
                          : const SizedBox.shrink(),
                    ],
                  ),
                ),
              )),
            ]),
            if (_addMenuOpen) _buildAddFloatingMenu(),
          ],
        ),
        bottomNavigationBar: isSelectionMode
            ? _buildSelectionBottomBar()
            : ListenableBuilder(
                listenable: Listenable.merge([_folderSelecting, _musicSelecting]),
                builder: (_, __) =>
                    ((_folderSelecting.value && showingFolder) ||
                            (_musicSelecting.value && _currentIndex == 2))
                        ? const SizedBox.shrink()
                        : _buildFloatingNavBar(),
              ),
      ),
    );
  }

  Widget _buildFoldersTab(
      LibraryProvider lib, SettingsProvider settings, AppLocalizations t) {
    return RefreshIndicator(
        onRefresh: _refreshLibrary,
        child: FoldersTab(
            byFolder: lib.byFolder,
            gridView: settings.foldersGridView,
            sortBy: settings.foldersSortBy,
            sortDesc: settings.foldersSortDesc,
            onTap: (folder) {
              final sample = lib.videos
                  .where((v) => v.folder == folder)
                  .firstOrNull;
              if (sample == null) return;
              final folderPath =
                  sample.path.substring(0, sample.path.lastIndexOf('/'));

              _openFolderInTab(folderPath, folder);
            },
            onMore: _buildFolderOptionsSheet,
            t: t));
  }

  void _buildVideoOptionsSheet(VideoItem video) {
    final t = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final lib = context.read<LibraryProvider>();
    final isHidden = lib.hiddenPaths.contains(video.path);
    final isFav = lib.isFavorite(video.path);

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Text(video.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: cs.onSurface,
                        fontWeight: FontWeight.w500,
                        fontSize: 14)),
              ),
              const SizedBox(height: 6),
              _sheetTile(
                  icon: Icons.play_arrow_rounded,
                  title: t.playVideo,
                  iconBg: cs.primaryContainer,
                  iconColor: cs.onPrimaryContainer,
                  onTap: () {
                    Navigator.pop(context);
                    _openPlayer(video);
                  }),
              _sheetTile(
                  icon: Icons.info_rounded,
                  title: t.videoInfo,
                  iconBg: cs.secondaryContainer,
                  iconColor: cs.onSecondaryContainer,
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => InfoScreen(video: video)));
                  }),
              const SizedBox(height: 6),
              _sheetTile(
                  icon: isFav
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  title: isFav ? t.removeFromFavorites : t.addToFavorites,
                  iconBg: cs.tertiaryContainer,
                  iconColor: cs.onTertiaryContainer,
                  onTap: () {
                    Navigator.pop(context);
                    lib.toggleFavorite(video.path);
                  }),
              _sheetTile(
                  icon: lib.isInPlaylist(video.path)
                      ? Icons.playlist_add_check_rounded
                      : Icons.playlist_add_rounded,
                  title: t.addToPlaylist,
                  iconBg: cs.tertiaryContainer,
                  iconColor: cs.onTertiaryContainer,
                  onTap: () {
                    Navigator.pop(context);
                    _showAddToPlaylistSheet(video);
                  }),
              _sheetTile(
                  icon: Icons.drive_file_rename_outline_rounded,
                  title: t.renameFile,
                  iconBg: cs.surfaceContainerHighest,
                  iconColor: cs.onSurfaceVariant,
                  onTap: () {
                    Navigator.pop(context);
                    _renameSingleWithSmartSheet(video);
                  }),
              const SizedBox(height: 6),
              _sheetTile(
                  icon: Icons.content_cut_rounded,
                  title: StreamStrings.of(context).menuCut,
                  iconBg: cs.secondaryContainer,
                  iconColor: cs.onSecondaryContainer,
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => ClipEditorScreen(
                                path: video.path,
                                name: video.name,
                                mode: ClipMode.video)));
                  }),
              _sheetTile(
                  icon: Icons.gif_box_rounded,
                  title: StreamStrings.of(context).menuGif,
                  iconBg: cs.secondaryContainer,
                  iconColor: cs.onSecondaryContainer,
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => ClipEditorScreen(
                                path: video.path,
                                name: video.name,
                                mode: ClipMode.gif)));
                  }),
              _sheetTile(
                  icon: Icons.library_music_rounded,
                  title: StreamStrings.of(context).menuToMusic,
                  iconBg: cs.secondaryContainer,
                  iconColor: cs.onSecondaryContainer,
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => ClipEditorScreen(
                                path: video.path,
                                name: video.name,
                                mode: ClipMode.audio)));
                  }),
              _sheetTile(
                  icon: Icons.subtitles_rounded,
                  title: StreamStrings.of(context).menuMergeSubs,
                  iconBg: cs.secondaryContainer,
                  iconColor: cs.onSecondaryContainer,
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) =>
                                SubtitleStudioScreen(videos: [video])));
                  }),
              const SizedBox(height: 6),
              _sheetTile(
                  icon: Icons.share_rounded,
                  title: t.share,
                  iconBg: cs.tertiaryContainer,
                  iconColor: cs.onTertiaryContainer,
                  onTap: () {
                    Navigator.pop(context);
                    Share.shareXFiles([XFile(video.path)],
                        subject: video.name);
                  }),
              _sheetTile(
                  icon: Icons.content_copy_rounded,
                  title: t.copyPath,
                  iconBg: cs.surfaceContainerHighest,
                  iconColor: cs.onSurfaceVariant,
                  onTap: () {
                    Navigator.pop(context);
                    Clipboard.setData(ClipboardData(text: video.path));
                    ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(t.pathCopiedToast)));
                  }),
              _sheetTile(
                  icon: Icons.folder_open_rounded,
                  title: t.openInFileManager,
                  iconBg: cs.surfaceContainerHighest,
                  iconColor: cs.onSurfaceVariant,
                  onTap: () {
                    Navigator.pop(context);
                    _openInFileManager(video);
                  }),
              const SizedBox(height: 6),
              _sheetTile(
                  icon: isHidden
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  title: isHidden ? t.unhide : t.hide,
                  iconBg: isHidden
                      ? cs.secondaryContainer
                      : cs.errorContainer,
                  iconColor: isHidden
                      ? cs.onSecondaryContainer
                      : cs.onErrorContainer,
                  onTap: () {
                    Navigator.pop(context);
                    isHidden
                        ? lib.unhideVideo(video.path)
                        : lib.hideVideo(video.path);
                  }),
              _sheetTile(
                  icon: Icons.delete_rounded,
                  title: t.delete,
                  iconBg: cs.errorContainer,
                  iconColor: cs.onErrorContainer,
                  onTap: () {
                    Navigator.pop(context);
                    _confirmDeleteFile(video);
                  }),
            ]),
          ),
        ),
      ),
    );
  }

  void _buildFolderOptionsSheet(
      String folderName, List<VideoItem> folderVideos) {
    final t = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final lib = context.read<LibraryProvider>();
    final totalSize = folderVideos.fold<int>(0, (s, v) => s + v.size);
    final sizeStr = totalSize < 1024 * 1024 * 1024
        ? '${(totalSize / (1024 * 1024)).toStringAsFixed(0)} MB'
        : '${(totalSize / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
    final allHidden =
        folderVideos.every((v) => lib.hiddenPaths.contains(v.path));
    final isFolderFav = lib.isFavorite(folderName);

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Column(children: [
                  Text(folderName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: cs.onSurface,
                          fontWeight: FontWeight.w500,
                          fontSize: 14)),
                  const SizedBox(height: 4),
                  Text(t.folderVideosCount(folderVideos.length, sizeStr),
                      style:
                          TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                ]),
              ),
              const SizedBox(height: 6),
              _sheetTile(
                  icon: Icons.play_arrow_rounded,
                  title: t.playAll,
                  iconBg: cs.primaryContainer,
                  iconColor: cs.onPrimaryContainer,
                  onTap: () {
                    Navigator.pop(context);
                    if (folderVideos.isNotEmpty) {
                      _openPlayer(folderVideos.first);
                    }
                  }),
              _sheetTile(
                  icon: Icons.folder_open_rounded,
                  title: StreamStrings.of(context).batchMergeTitle,
                  iconBg: cs.secondaryContainer,
                  iconColor: cs.onSecondaryContainer,
                  onTap: () {
                    Navigator.pop(context);
                    final sample = folderVideos.first;
                    final folderPath = sample.path
                        .substring(0, sample.path.lastIndexOf('/'));
                    _openFolderInTab(folderPath, folderName);
                  }),
              _sheetTile(
                  icon: Icons.shuffle_rounded,
                  title: t.shufflePlay,
                  iconBg: cs.tertiaryContainer,
                  iconColor: cs.onTertiaryContainer,
                  onTap: () {
                    Navigator.pop(context);
                    if (folderVideos.isNotEmpty) {
                      folderVideos.shuffle();
                      _openPlayer(folderVideos.first);
                    }
                  }),
              const SizedBox(height: 6),
              _sheetTile(
                  icon: isFolderFav
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  title: isFolderFav
                      ? t.removeFromFavorites
                      : t.addToFavorites,
                  iconBg: cs.tertiaryContainer,
                  iconColor: cs.onTertiaryContainer,
                  onTap: () {
                    Navigator.pop(context);
                    lib.toggleFavorite(folderName);
                  }),
              const SizedBox(height: 6),
              _sheetTile(
                  icon: allHidden
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  title: allHidden ? t.unhideAll : t.hideAll,
                  iconBg: cs.errorContainer,
                  iconColor: cs.onErrorContainer,
                  onTap: () {
                    Navigator.pop(context);
                    for (final v in folderVideos) {
                      allHidden
                          ? lib.unhideVideo(v.path)
                          : lib.hideVideo(v.path);
                    }
                  }),
              _sheetTile(
                  icon: Icons.delete_rounded,
                  title: t.deleteFolder,
                  iconBg: cs.errorContainer,
                  iconColor: cs.onErrorContainer,
                  onTap: () {
                    Navigator.pop(context);
                    _confirmDeleteFolder(folderVideos);
                  }),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _sheetTile({
    required IconData icon,
    required String title,
    Color? iconBg,
    Color? iconColor,
    VoidCallback? onTap,
    bool enabled = true,
  }) {
    final t = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    return Opacity(
      opacity: enabled ? 1.0 : 0.5,
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
              color: iconBg ?? cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, color: iconColor ?? cs.onSurfaceVariant, size: 22),
        ),
        title: Text(title,
            style: TextStyle(
                color: enabled ? cs.onSurface : cs.onSurfaceVariant,
                fontSize: 14)),
        onTap: enabled
            ? onTap
            : () => ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(t.comingSoon))),
      ),
    );
  }

  void _showAddToPlaylistSheet(VideoItem video) {
    final t = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      isScrollControlled: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: Consumer<LibraryProvider>(
            builder: (context, lib, _) {
              final playlists = lib.playlists;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Row(children: [
                      Expanded(
                          child: Text(t.addToPlaylistSheetTitle,
                              style:
                                  Theme.of(context).textTheme.titleMedium)),
                    ]),
                  ),
                  if (playlists.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(t.noPlaylistsYetMessage,
                          style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant)),
                    )
                  else
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: playlists.length,
                        itemBuilder: (context, i) {
                          final pl = playlists[i];
                          final contains = pl.videoPaths.contains(video.path);
                          return ListTile(
                            leading: Icon(contains
                                ? Icons.check_circle_rounded
                                : Icons.playlist_play_rounded),
                            title: Text(pl.name),
                            subtitle: Text(t.fileCount(pl.videoPaths.length)),
                            onTap: () async {
                              if (contains) {
                                await lib.removeFromPlaylist(
                                    pl.id, video.path);
                              } else {
                                await lib.addToPlaylist(pl.id, video.path);
                              }
                            },
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 6),
                  ListTile(
                    leading: const Icon(Icons.add_rounded),
                    title: Text(t.createNewPlaylistOption),
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      _createPlaylistDialog(addVideo: video);
                    },
                  ),
                  const SizedBox(height: 8),
                ],
              );
            },
          ),
        );
      },
    );
  }

  void _createPlaylistDialog({VideoItem? addVideo}) {
    final t = AppLocalizations.of(context)!;
    final controller = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.createPlaylistTitle),
        content: TextField(
            controller: controller,
            decoration: InputDecoration(hintText: t.newPlaylistNameHint),
            autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(t.cancel)),
          TextButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isEmpty) return;
              final playlist =
                  await context.read<LibraryProvider>().createPlaylist(name);
              if (addVideo != null) {
                await context
                    .read<LibraryProvider>()
                    .addToPlaylist(playlist.id, addVideo.path);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(t.okButton),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }

  void _confirmDeleteFile(VideoItem video) {
    final t = AppLocalizations.of(context)!;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.deleteFileTitle),
        content: Text(t.deleteFileConfirm(video.name)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(t.cancel)),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final item = await TrashService.instance.moveToTrash(video);
              if (!mounted) return;
              if (item == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(t.trashMoveFailed)));
                return;
              }
              await context.read<LibraryProvider>().scan();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(t.trashMovedSingle(video.name)),
                  action: SnackBarAction(
                    label: t.undo,
                    onPressed: () async {
                      await TrashService.instance.restoreItem(item);
                      if (!mounted) return;
                      context.read<LibraryProvider>().scan();
                    },
                  ),
                ),
              );
            },
            child: Text(t.delete,
                style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteFolder(List<VideoItem> videos) {
    if (videos.isEmpty) return;
    final t = AppLocalizations.of(context)!;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.deleteFolderTitle),
        content: Text(t.deleteFolderConfirm(videos.length)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(t.cancel)),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final moved = await TrashService.instance.moveManyToTrash(videos);
              if (!mounted) return;
              await context.read<LibraryProvider>().scan();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(t.trashMovedMultiple(moved.length)),
                  action: SnackBarAction(
                    label: t.undo,
                    onPressed: () async {
                      for (final item in moved) {
                        await TrashService.instance.restoreItem(item);
                      }
                      if (!mounted) return;
                      context.read<LibraryProvider>().scan();
                    },
                  ),
                ),
              );
            },
            child: Text(t.delete,
                style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _openInFileManager(VideoItem video) async {
    final t = AppLocalizations.of(context)!;
    final uri = Uri.parse('file://${File(video.path).parent.path}');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.fileManagerError)));
    }
  }
}

class _SetPinDialog extends StatefulWidget {
  final AppLocalizations t;
  const _SetPinDialog({required this.t});

  @override
  State<_SetPinDialog> createState() => _SetPinDialogState();
}

class _SetPinDialogState extends State<_SetPinDialog> {
  final _pinCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pinCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final pin = _pinCtrl.text.trim();
    final confirm = _confirmCtrl.text.trim();
    if (pin.length < 4 || pin.length > 6) {
      setState(() => _error = widget.t.pinInvalidLength);
      return;
    }
    if (pin != confirm) {
      setState(() => _error = widget.t.pinMismatch);
      return;
    }
    Navigator.pop(context, pin);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.t.setPinTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.t.setPinBody),
          const SizedBox(height: 16),
          TextField(
            controller: _pinCtrl,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            autofocus: true,
            decoration: InputDecoration(
              labelText: widget.t.pinLabel,
              counterText: '',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _confirmCtrl,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: widget.t.pinConfirmLabel,
              counterText: '',
            ),
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!,
                style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12)),
          ],
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(widget.t.cancel)),
        FilledButton(
            onPressed: _submit, child: Text(widget.t.setPinButton)),
      ],
    );
  }
}

class _VerifyPinDialog extends StatefulWidget {
  final AppLocalizations t;
  final String hash;
  final String salt;
  const _VerifyPinDialog({
    required this.t,
    required this.hash,
    required this.salt,
  });

  @override
  State<_VerifyPinDialog> createState() => _VerifyPinDialogState();
}

class _VerifyPinDialogState extends State<_VerifyPinDialog> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final pin = _ctrl.text.trim();
    if (PinHasher.verify(pin, widget.salt, widget.hash)) {
      Navigator.pop(context, true);
    } else {
      setState(() => _error = widget.t.pinIncorrect);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.t.enterPinTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.t.enterPinBody),
          const SizedBox(height: 16),
          TextField(
            controller: _ctrl,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            autofocus: true,
            decoration: InputDecoration(
              labelText: widget.t.pinLabel,
              counterText: '',
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(widget.t.cancel)),
        FilledButton(
            onPressed: _submit, child: Text(widget.t.unlockButton)),
      ],
    );
  }
}
