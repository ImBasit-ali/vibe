class TrashItem {
  final String id;
  final String path;
  final String title;
  final bool isVideo;
  final DateTime deletedAt;

  TrashItem({
    required this.id,
    required this.path,
    required this.title,
    required this.isVideo,
    required this.deletedAt,
  });

  String get type => isVideo ? 'video' : 'audio';
  String get name => title;
}
