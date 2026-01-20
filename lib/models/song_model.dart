import 'package:on_audio_query/on_audio_query.dart' as onaq;

class SongModel {
  final int id;
  final String title;
  final String? artist;
  final String uri;
  final Duration duration;
  final String? albumArt;
  final bool isFavorite;

  SongModel({
    required this.id,
    required this.title,
    this.artist,
    required this.uri,
    required this.duration,
    this.albumArt,
    this.isFavorite = false,
  });

  /// ✅ Convert from on_audio_query's SongModel to your app's SongModel
  factory SongModel.fromOnAudioQuery(onaq.SongModel s, {bool isFavorite = false}) {
    return SongModel(
      id: s.id,
      title: s.title,
      artist: s.artist,
      uri: s.data,
      duration: Duration(milliseconds: s.duration ?? 0),
      albumArt: s.album ?? '',
      isFavorite: isFavorite,

    );
  }

  /// ✅ Convert your model to a simple map (e.g. for Hive, SQLite, etc.)
  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'artist': artist,
    'uri': uri,
    'duration': duration.inMilliseconds,
    'albumArt': albumArt,
    'isFavorite': isFavorite ? 1 : 0, // store as int if DB needs it

  };

  /// ✅ Create from Map (used when restoring from local DB)
  static SongModel fromMap(Map m) => SongModel(
    id: m['id'] as int,
    title: m['title'] as String,
    artist: m['artist'] as String?,
    uri: m['uri'] as String,
    duration: Duration(milliseconds: m['duration'] as int),
    albumArt: m['albumArt'] as String?,
    isFavorite: (m['isFavorite'] == null) ? false : (m['isFavorite'] == 1 || m['isFavorite'] == true),

  );
}
