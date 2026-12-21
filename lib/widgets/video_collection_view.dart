import 'package:flutter/material.dart';
import '../models/video_item.dart';
import '../services/natural_sort.dart';
import 'video_card.dart';
import 'view_options_sheet.dart';

export 'expressive_header.dart' show ActionCapsule, ActionCapsuleItem;

/// ترتيب قائمة فيديوهات. 'default' يُبقي الترتيب كما هو (مع إمكانية عكسه).
List<VideoItem> sortVideos(List<VideoItem> list, String by, bool desc) {
  final l = List<VideoItem>.from(list);
  switch (by) {
    case 'name':
      l.sort((a, b) => naturalCompare(a.name, b.name));
    case 'date':
      l.sort((a, b) => a.modified.compareTo(b.modified));
    case 'duration':
      l.sort((a, b) => a.duration.compareTo(b.duration));
    case 'size':
      l.sort((a, b) => a.size.compareTo(b.size));
    case 'type':
      l.sort((a, b) {
        final r = a.extension.compareTo(b.extension);
        return r != 0 ? r : naturalCompare(a.name, b.name);
      });
  }
  return desc ? l.reversed.toList() : l;
}

/// قائمة أو شبكة فيديوهات (للمفضلة والأخيرة).
class VideoCollectionView extends StatelessWidget {
  final List<VideoItem> videos;
  final String? currentPath;
  final bool grid;
  final int columns;
  final void Function(VideoItem) onOpen;
  final void Function(VideoItem) onMore;

  const VideoCollectionView({
    super.key,
    required this.videos,
    required this.currentPath,
    required this.grid,
    required this.columns,
    required this.onOpen,
    required this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    if (grid) {
      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          childAspectRatio: gridAspect(columns),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
        ),
        itemCount: videos.length,
        itemBuilder: (_, i) => VideoGridCard(
          video: videos[i],
          compact: columns > 2,
          isPlaying: videos[i].path == currentPath,
          onTap: () => onOpen(videos[i]),
          onMoreTap: () => onMore(videos[i]),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(top: 4, bottom: 90),
      itemCount: videos.length,
      itemBuilder: (_, i) => VideoCard(
        video: videos[i],
        isPlaying: videos[i].path == currentPath,
        onTap: () => onOpen(videos[i]),
        onMoreTap: () => onMore(videos[i]),
      ),
    );
  }
}
