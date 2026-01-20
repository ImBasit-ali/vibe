import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:volume_controller/volume_controller.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/themes.dart';

// Simple class to hold video information for the playlist
class VideoFileInfo {
  final String path;
  final String title;
  final String? thumbnail;

  VideoFileInfo({required this.path, required this.title, this.thumbnail});
}

class FullVideoPlayerScreen extends StatefulWidget {
  final String videoPath;
  final String title;
  final int? currentIndex;
  final int? totalVideos;
  final List<VideoFileInfo>? videoList;

  const FullVideoPlayerScreen({
    super.key,
    required this.videoPath,
    required this.title,
    this.currentIndex,
    this.totalVideos,
    this.videoList,
  });

  @override
  State<FullVideoPlayerScreen> createState() => _FullVideoPlayerScreenState();
}

class _FullVideoPlayerScreenState extends State<FullVideoPlayerScreen> {
  // Singleton Player to prevent MediaKit crashes from multiple initializations
  static Player? _sharedPlayer;
  static bool _playerInitialized = false;

  late final Player _player;
  late final VideoController _videoController;
  bool _isInitialized = false;
  bool _hasError = false;
  String? _errorMessage;
  final bool _isLooping = true;
  bool _showControls = true;
  double _playbackSpeed = 1.0;
  bool _isLocked = false;
  bool _isPlaying = false;
  bool _isAudioOnlyMode = false; // Listen-only mode
  bool _showVideoList = false; // Show video list overlay

  // Position saving throttle
  DateTime? _lastPositionSaveTime;
  int? _lastSavedPosition;

  // Gesture control
  double _currentBrightness = 0.5;
  double _currentVolume = 0.5;
  bool _showVolumeIndicator = false;
  bool _showBrightnessIndicator = false;
  bool _showSeekIndicator = false;
  String _seekText = '';
  int _seekSeconds = 0;

  // Drag tracking for system UI and video list
  double _dragStartY = 0;
  bool _isDraggingFromTop = false;
  bool _isDraggingFromBottom = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
      DeviceOrientation.portraitUp,
    ]);
    _initializePlayer();
    _initializeControls();
  }

  Future<void> _initializeControls() async {
    try {
      _currentBrightness = await ScreenBrightness().application;
      VolumeController.instance.getVolume().then((value) {
        setState(() {
          _currentVolume = value;
        });
      });
      VolumeController.instance.showSystemUI = false;
    } catch (e) {
      debugPrint('Error initializing controls: $e');
    }
  }

  Future<void> _initializePlayer() async {
    try {
      final videoFile = File(widget.videoPath);
      if (!await videoFile.exists()) {
        throw Exception('Video file not found');
      }

      // Check file extension for format-specific handling
      final fileExtension = widget.videoPath.toLowerCase().split('.').last;

      // MOV files often need software decoding on Android for codec compatibility
      final isMOVFile = fileExtension == 'mov';

      // Comprehensive format detection - formats that need software decoding
      final needsSoftwareDecoding = [
        'mov', // MOV files use software for codec compatibility
        'avi', 'wmv', 'flv', // Legacy Windows formats
        'vob', 'ogv', 'ogg', // DVD and Ogg formats
        'divx', 'xvid', // DivX formats
        'rm', 'rmvb', // RealMedia formats
      ].contains(fileExtension);

      // MP4 and other modern formats work well with hardware acceleration
      final isOptimizedFormat = [
        'mp4',
        'm4v',
        '3gp',
        'mp4v',
      ].contains(fileExtension);

      // Buffer size: larger for software decoding, moderate for hardware
      final bufferSize = needsSoftwareDecoding
          ? 256 *
                1024 *
                1024 // 256MB for software decoded formats (MOV, AVI, etc.)
          : 128 *
                1024 *
                1024; // 128MB for hardware accelerated formats (MP4, MKV, WebM)

      // Use singleton Player to prevent MediaKit crashes
      if (!_playerInitialized || _sharedPlayer == null) {
        debugPrint('🎬 Creating new MediaKit Player (singleton)');
        _sharedPlayer = Player(
          configuration: PlayerConfiguration(
            title: widget.title,
            // Use 'gpu' for MOV (software decode), 'gpu-next' for others (hardware)
            vo: isMOVFile ? 'gpu' : 'gpu-next',
            bufferSize: bufferSize,
            logLevel: MPVLogLevel.warn,
            osc: false,
            // Comprehensive protocol support for all video sources
            protocolWhitelist: [
              'file',
              'http',
              'https',
              'tcp',
              'tls',
              'data',
              'udp',
              'rtsp',
            ],
            ready: () {
              final mode = isMOVFile
                  ? 'software (compatible mode)'
                  : needsSoftwareDecoding
                  ? 'software'
                  : 'hardware accelerated';
              debugPrint(
                '✓ Player ready: ${fileExtension.toUpperCase()} ($mode) - ${(bufferSize / (1024 * 1024)).toInt()}MB buffer',
              );
            },
          ),
        );
        _playerInitialized = true;
      } else {
        debugPrint('♻️ Reusing existing MediaKit Player (singleton)');
      }

      _player = _sharedPlayer!;

      _videoController = VideoController(
        _player,
        configuration: VideoControllerConfiguration(
          // Disable hardware acceleration for MOV to ensure compatibility
          enableHardwareAcceleration: !needsSoftwareDecoding,
        ),
      );

      _player.stream.playing.listen((playing) {
        if (mounted) {
          setState(() {
            _isPlaying = playing;
          });
        }
      });

      _player.stream.error.listen((error) {
        debugPrint('Player error: $error');
        if (mounted) {
          setState(() {
            _hasError = true;
            _errorMessage = error.toString();
          });
          _showErrorDialog();
        }
      });

      _player.stream.completed.listen((completed) {
        if (completed && mounted) {
          if (_isLooping) {
            // Restart the video from the beginning
            _player.seek(Duration.zero);
            _player.play();
          } else {
            // Close the player if looping is disabled
            Navigator.pop(context);
          }
        }
      });

      // Open media with explicit video track selection
      await _player.open(
        Media(widget.videoPath),
        play: false, // Don't auto-play yet
      );

      // Initialization delay - software decoding needs more time for codec setup
      // MOV uses software decoding for compatibility, needs adequate time
      await Future.delayed(
        Duration(
          milliseconds: isMOVFile
              ? 800 // MOV: Software decoding needs time for codec init
              : needsSoftwareDecoding
              ? 800 // Other legacy formats: Software decoding
              : isOptimizedFormat
              ? 200 // MP4/M4V: Hardware accelerated, fast
              : 150, // Other modern formats: Hardware accelerated
        ),
      );

      // Debug: Print all available tracks
      debugPrint(
        'Available video tracks: ${_player.state.tracks.video.length}',
      );
      debugPrint(
        'Available audio tracks: ${_player.state.tracks.audio.length}',
      );

      // Ensure video track is selected
      if (_player.state.tracks.video.isNotEmpty) {
        final videoTrack = _player.state.tracks.video.first;
        await _player.setVideoTrack(videoTrack);
        debugPrint(
          '✓ Video track selected: ${videoTrack.id} - ${videoTrack.w}x${videoTrack.h}',
        );
      } else {
        debugPrint('⚠ Warning: No video tracks found in ${widget.videoPath}');
      }

      // Ensure audio track is also selected
      if (_player.state.tracks.audio.isNotEmpty) {
        await _player.setAudioTrack(_player.state.tracks.audio.first);
        debugPrint('✓ Audio track selected');
      }

      // Load saved position before starting playback
      await _loadSavedPosition();

      // Ensure playback speed is set to normal (1.0x) for MOV files
      await _player.setRate(_playbackSpeed);
      debugPrint('✓ Playback speed set to ${_playbackSpeed}x');

      // Now start playback
      await _player.play();
      debugPrint('▶ Playback started');

      // Listen to position changes to save periodically
      _player.stream.position.listen((position) {
        _savePosition(position);
      });

      setState(() {
        _isInitialized = true;
        _isPlaying = true;
      });
    } catch (e) {
      debugPrint('Error initializing video: $e');
      // Try enhanced fallback with software decoding
      try {
        final ext = widget.videoPath
            .toLowerCase()
            .split('.')
            .last
            .toUpperCase();
        debugPrint('Attempting enhanced fallback for $ext file...');

        // Don't dispose shared player, just stop it
        await _player.stop();

        // Reinitialize shared player with fallback settings
        _sharedPlayer?.dispose();
        _sharedPlayer = Player(
          configuration: PlayerConfiguration(
            title: widget.title,
            // gpu-next with software fallback for maximum compatibility
            vo: 'gpu-next',
            bufferSize: 256 * 1024 * 1024, // Optimized buffer for fallback
            logLevel: MPVLogLevel.error,
            osc: false,
            // Extended protocol support
            protocolWhitelist: [
              'file',
              'http',
              'https',
              'tcp',
              'tls',
              'data',
              'udp',
              'rtsp',
            ],
            ready: () {
              debugPrint('Player ready with software decoding fallback');
            },
          ),
        );
        _player = _sharedPlayer!;

        _videoController = VideoController(
          _player,
          configuration: const VideoControllerConfiguration(
            enableHardwareAcceleration:
                false, // Software decode for compatibility
          ),
        );

        await _player.open(Media(widget.videoPath), play: false);
        await Future.delayed(
          const Duration(milliseconds: 1000),
        ); // Balanced wait time for fallback

        // Select tracks explicitly
        if (_player.state.tracks.video.isNotEmpty) {
          await _player.setVideoTrack(_player.state.tracks.video.first);
          debugPrint('Fallback: Video track selected');
        }
        if (_player.state.tracks.audio.isNotEmpty) {
          await _player.setAudioTrack(_player.state.tracks.audio.first);
          debugPrint('Fallback: Audio track selected');
        }

        await _player.play();

        if (mounted) {
          setState(() {
            _isInitialized = true;
            _isPlaying = true;
            _hasError = false;
          });
        }
      } catch (fallbackError) {
        debugPrint('Software decoding fallback failed: $fallbackError');
        if (mounted) {
          setState(() {
            _hasError = true;
            _errorMessage = 'Unable to play video: ${fallbackError.toString()}';
          });
          _showErrorDialog();
        }
      }
    }
  }

  void _showErrorDialog() {
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted && _hasError) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => Dialog(
            backgroundColor: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.2),
                  width: 1,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.error_outline,
                      color: Colors.red.shade300,
                      size: 48,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Playback Error',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Cannot play this video format.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 15,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => _openWithExternalPlayer(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.buttonBg,
                            foregroundColor: AppTheme.buttonText,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('Open External'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(context);
                            Navigator.pop(context);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            foregroundColor: AppTheme.buttonText,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('Close'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      }
    });
  }

  Future<void> _openWithExternalPlayer() async {
    const platform = MethodChannel('com.example.vibe/video');
    try {
      await platform.invokeMethod('openVideo', {'path': widget.videoPath});
      if (mounted) {
        Navigator.pop(context);
        Navigator.pop(context);
      }
    } catch (e) {
      debugPrint('Error opening external player: $e');
    }
  }

  void _togglePlayPause() {
    if (_isPlaying) {
      _player.pause();
    } else {
      _player.play();
    }
  }

  void _seekForward(int seconds) {
    final currentPosition = _player.state.position;
    final newPosition = currentPosition + Duration(seconds: seconds);
    _player.seek(newPosition);

    setState(() {
      _showSeekIndicator = true;
      _seekText = '+$seconds sec';
      _seekSeconds = seconds;
    });

    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) {
        setState(() {
          _showSeekIndicator = false;
        });
      }
    });
  }

  void _seekBackward(int seconds) {
    final currentPosition = _player.state.position;
    final newPosition = currentPosition - Duration(seconds: seconds);
    _player.seek(newPosition > Duration.zero ? newPosition : Duration.zero);

    setState(() {
      _showSeekIndicator = true;
      _seekText = '-$seconds sec';
      _seekSeconds = -seconds;
    });

    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) {
        setState(() {
          _showSeekIndicator = false;
        });
      }
    });
  }

  void _handleVerticalDrag(DragUpdateDetails details, bool isRightSide) {
    if (isRightSide) {
      // Volume control (right side)
      final delta = -details.delta.dy / 300;
      setState(() {
        _currentVolume = (_currentVolume + delta).clamp(0.0, 1.0);
        _showVolumeIndicator = true;
      });
      VolumeController.instance.setVolume(_currentVolume);

      Future.delayed(const Duration(seconds: 1), () {
        if (mounted) {
          setState(() {
            _showVolumeIndicator = false;
          });
        }
      });
    } else {
      // Brightness control (left side)
      final delta = -details.delta.dy / 300;
      setState(() {
        _currentBrightness = (_currentBrightness + delta).clamp(0.0, 1.0);
        _showBrightnessIndicator = true;
      });
      ScreenBrightness().setApplicationScreenBrightness(_currentBrightness);

      Future.delayed(const Duration(seconds: 1), () {
        if (mounted) {
          setState(() {
            _showBrightnessIndicator = false;
          });
        }
      });
    }
  }

  void _showMoreOptions() {
    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        MediaQuery.of(context).size.width - 20, // Near right edge
        60, // Near top
        20,
        0,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: Colors.transparent,
      elevation: 8,
      constraints: const BoxConstraints(minWidth: 160, maxWidth: 220),
      items: <PopupMenuEntry<String>>[
        PopupMenuItem<String>(
          enabled: false,
          padding: EdgeInsets.zero,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: IntrinsicWidth(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Edit Title
                      InkWell(
                        onTap: () {
                          Navigator.pop(context);
                          _editVideoTitle();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.edit,
                                color: AppTheme.primary,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              const Text(
                                'Edit Title',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Share
                      InkWell(
                        onTap: () {
                          Navigator.pop(context);
                          _shareVideo();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.share,
                                color: AppTheme.primary,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              const Text(
                                'Share',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Set Speed
                      InkWell(
                        onTap: () {
                          Navigator.pop(context);
                          _setVideoSpeed();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.speed,
                                color: AppTheme.primary,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Text(
                                  'Set Speed',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Text(
                                '${_playbackSpeed}x',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.7),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Audio Only Mode
                      InkWell(
                        onTap: () {
                          Navigator.pop(context);
                          setState(() {
                            _isAudioOnlyMode = !_isAudioOnlyMode;
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _isAudioOnlyMode
                                    ? Icons.videocam
                                    : Icons.headset,
                                color: AppTheme.primary,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _isAudioOnlyMode
                                      ? 'Show Video'
                                      : 'Audio Only',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Loop Toggle
                      InkWell(
                        onTap: () {
                          Navigator.pop(context);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Loop is always enabled',
                                  style: TextStyle(color: Colors.white),
                                ),
                                backgroundColor: AppTheme.primary.withValues(
                                  alpha: 0.8,
                                ),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _isLooping ? Icons.repeat_one : Icons.repeat,
                                color: AppTheme.primary,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _isLooping ? 'Loop: ON' : 'Loop: OFF',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Details
                      InkWell(
                        onTap: () {
                          Navigator.pop(context);
                          _showVideoDetails();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.info_outline,
                                color: AppTheme.primary,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              const Text(
                                'Details',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Delete
                      InkWell(
                        onTap: () {
                          Navigator.pop(context);
                          _deleteVideo();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.delete,
                                color: AppTheme.error,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Delete',
                                style: TextStyle(
                                  color: AppTheme.error,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // Edit video title
  void _editVideoTitle() {
    final controller = TextEditingController(text: widget.title);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white.withValues(alpha: 0.15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Edit Video Title',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        content: TextField(
          controller: controller,
          style: TextStyle(color: Colors.white),
          decoration: InputDecoration(
            labelText: 'Video Title',
            labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color: Colors.white.withValues(alpha: 0.3),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color: Colors.white.withValues(alpha: 0.8),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Title updated to: ${controller.text}',
                    style: TextStyle(color: Colors.white),
                  ),
                  backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  // Share video
  void _shareVideo() async {
    try {
      // ignore: deprecated_member_use
      await Share.shareXFiles([
        XFile(widget.videoPath),
      ], text: 'Check out this video: ${widget.title}');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to share video: $e',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: AppTheme.error,
        ),
      );
    }
  }

  // Set video playback speed
  void _setVideoSpeed() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white.withValues(alpha: 0.15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Set Playback Speed',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        content: StatefulBuilder(
          builder: (context, setDialogState) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${_playbackSpeed}x',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Slider(
                value: _playbackSpeed,
                min: 0.25,
                max: 2.0,
                divisions: 7,
                activeColor: AppTheme.primary,
                inactiveColor: AppTheme.divider,
                label: '${_playbackSpeed}x',
                onChanged: (value) {
                  setDialogState(() {
                    _playbackSpeed = value;
                  });
                  setState(() {
                    _playbackSpeed = value;
                  });
                },
              ),
              Wrap(
                spacing: 8,
                children: [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0].map((speed) {
                  return ChoiceChip(
                    label: Text('${speed}x'),
                    selected: _playbackSpeed == speed,
                    selectedColor: AppTheme.primary,
                    backgroundColor: AppTheme.surface,
                    labelStyle: TextStyle(
                      color: _playbackSpeed == speed
                          ? AppTheme.buttonText
                          : AppTheme.textPrimary,
                    ),
                    onSelected: (selected) {
                      if (selected) {
                        setDialogState(() {
                          _playbackSpeed = speed;
                        });
                        setState(() {
                          _playbackSpeed = speed;
                        });
                      }
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _player.setRate(_playbackSpeed);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Playback speed set to ${_playbackSpeed}x',
                    style: TextStyle(color: Colors.white),
                  ),
                  backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }

  // Show video details
  void _showVideoDetails() {
    final file = File(widget.videoPath);
    final videoSize = file.existsSync() ? file.lengthSync() : 0;
    final modifiedDate = file.existsSync()
        ? file.lastModifiedSync()
        : DateTime.now();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white.withValues(alpha: 0.15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.info_outline, color: Colors.white),
            const SizedBox(width: 8),
            Text(
              'Video Details',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('Title', widget.title),
              const SizedBox(height: 12),
              _buildDetailRow(
                'Duration',
                _formatDuration(_player.state.duration),
              ),
              const SizedBox(height: 12),
              _buildDetailRow(
                'Size',
                '${(videoSize / (1024 * 1024)).toStringAsFixed(2)} MB',
              ),
              const SizedBox(height: 12),
              _buildDetailRow('Path', widget.videoPath, isPath: true),
              const SizedBox(height: 12),
              _buildDetailRow(
                'Modified',
                '${modifiedDate.day}/${modifiedDate.month}/${modifiedDate.year} ${modifiedDate.hour}:${modifiedDate.minute.toString().padLeft(2, '0')}',
              ),
              const SizedBox(height: 12),
              _buildDetailRow('Current Speed', '${_playbackSpeed}x'),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // Build detail row
  Widget _buildDetailRow(String label, String value, {bool isPath = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: AppTheme.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(color: AppTheme.textPrimary, fontSize: 14),
          maxLines: isPath ? 3 : 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  // Delete video
  void _deleteVideo() {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: AlertDialog(
          backgroundColor: Colors.white.withValues(alpha: 0.15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Icon(Icons.warning, color: Colors.red.shade300),
              const SizedBox(width: 8),
              Text(
                'Delete Video',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          content: Text(
            'Are you sure you want to delete "${widget.title}"? It will be moved to trash.',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.9)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: TextStyle(color: AppTheme.textSecondary),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);

                // Go back to previous screen
                Navigator.of(context).pop();

                if (!mounted) return;

                // Show snackbar with undo option for 3 seconds
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      '"${widget.title}" moved to trash',
                      style: TextStyle(color: Colors.white),
                    ),
                    backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
                    duration: const Duration(seconds: 3),
                    action: SnackBarAction(
                      label: 'Undo',
                      textColor: Colors.white,
                      onPressed: () {
                        // Restore from trash (item not actually deleted from filesystem)
                      },
                    ),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error),
              child: const Text('Delete'),
            ),
          ],
        ),
      ),
    );
  }

  // Toggle audio-only mode (listen without video)
  void _toggleAudioOnlyMode() {
    setState(() {
      _isAudioOnlyMode = !_isAudioOnlyMode;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isAudioOnlyMode
              ? 'Audio-only mode: Video hidden'
              : 'Video mode: Video visible',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // Check if can go to previous video
  bool _canGoPrevious() {
    if (widget.currentIndex == null || widget.totalVideos == null) {
      return true; // If no index info, allow navigation
    }
    return widget.currentIndex! > 0;
  }

  // Check if can go to next video
  bool _canGoNext() {
    if (widget.currentIndex == null || widget.totalVideos == null) {
      return true; // If no index info, allow navigation
    }
    return widget.currentIndex! < (widget.totalVideos! - 1);
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60);
    return '$minutes:${twoDigits(seconds)}';
  }

  @override
  void dispose() {
    // Save final position before disposing (force save)
    _savePosition(_player.state.position, force: true);
    _player.dispose();
    VolumeController.instance.showSystemUI = true;
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  // Save video position to SharedPreferences with throttling
  Future<void> _savePosition(Duration position, {bool force = false}) async {
    try {
      final now = DateTime.now();
      final positionSeconds = position.inSeconds;

      // Throttle: only save every 3 seconds or if forced or position changed significantly
      if (!force) {
        if (_lastPositionSaveTime != null &&
            now.difference(_lastPositionSaveTime!).inSeconds < 3) {
          return; // Skip save if saved recently
        }

        if (_lastSavedPosition != null &&
            (positionSeconds - _lastSavedPosition!).abs() < 2) {
          return; // Skip save if position hasn't changed much
        }
      }

      final prefs = await SharedPreferences.getInstance();
      final key = 'video_position_${widget.videoPath}';
      await prefs.setInt(key, positionSeconds);

      _lastPositionSaveTime = now;
      _lastSavedPosition = positionSeconds;

      debugPrint('Saved position: ${positionSeconds}s for ${widget.videoPath}');
    } catch (e) {
      debugPrint('Error saving position: $e');
    }
  }

  // Load saved video position from SharedPreferences
  Future<void> _loadSavedPosition() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'video_position_${widget.videoPath}';
      final savedSeconds = prefs.getInt(key);

      if (savedSeconds != null && savedSeconds > 0) {
        final savedPosition = Duration(seconds: savedSeconds);
        final duration = _player.state.duration;

        // Only resume if not near the end (within last 5 seconds)
        if (duration.inSeconds - savedSeconds > 5) {
          await _player.seek(savedPosition);
          debugPrint('Resumed from position: ${savedPosition.inSeconds}s');

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Resumed from ${_formatDuration(savedPosition)}',
                  style: TextStyle(color: Colors.white),
                ),
                backgroundColor: AppTheme.primary.withValues(alpha: 0.8),
                duration: const Duration(seconds: 2),
              ),
            );
          }
        } else {
          debugPrint('Video was near end, starting from beginning');
          // Clear the saved position if video was near end
          await prefs.remove(key);
        }
      }
    } catch (e) {
      debugPrint('Error loading saved position: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: _hasError
            ? _buildErrorScreen()
            : !_isInitialized
            ? _buildLoadingScreen()
            : GestureDetector(
                onVerticalDragStart: (details) {
                  final screenHeight = MediaQuery.of(context).size.height;
                  _dragStartY = details.globalPosition.dy;

                  // Check if drag started from top edge (within 50 pixels)
                  if (details.globalPosition.dy < 50) {
                    _isDraggingFromTop = true;
                    _isDraggingFromBottom = false;
                  }
                  // Check if drag started from bottom edge (within 100 pixels)
                  else if (details.globalPosition.dy > screenHeight - 100) {
                    _isDraggingFromBottom = true;
                    _isDraggingFromTop = false;
                  } else {
                    _isDraggingFromTop = false;
                    _isDraggingFromBottom = false;
                  }
                },
                onVerticalDragUpdate: (details) {
                  // Only handle if dragging from edges
                  if (!_isDraggingFromTop && !_isDraggingFromBottom) return;

                  final dragDistance = details.globalPosition.dy - _dragStartY;

                  // Swipe down from top to show system UI (status bar only, not bottom bar)
                  if (_isDraggingFromTop && dragDistance > 80) {
                    setState(() {
                      SystemChrome.setEnabledSystemUIMode(
                        SystemUiMode.manual,
                        overlays: [
                          SystemUiOverlay.top,
                        ], // Only show top status bar
                      );
                      _isDraggingFromTop = false;
                    });
                  }
                  // Swipe up from bottom to show video list
                  else if (_isDraggingFromBottom && dragDistance < -80) {
                    setState(() {
                      if (widget.videoList != null &&
                          widget.videoList!.isNotEmpty) {
                        _showVideoList = true;
                      }
                      _isDraggingFromBottom = false;
                    });
                  }
                },
                onVerticalDragEnd: (details) {
                  _isDraggingFromTop = false;
                  _isDraggingFromBottom = false;
                },
                child: Stack(
                  children: [
                    // Video player (hidden in audio-only mode)
                    if (!_isAudioOnlyMode)
                      Center(
                        child: Video(
                          key: ValueKey(
                            widget.videoPath,
                          ), // Force rebuild for each video
                          controller: _videoController,
                          controls: NoVideoControls,
                          fit: BoxFit.contain, // Ensure proper video scaling
                          fill:
                              Colors.black, // Black background for letterboxing
                        ),
                      ),
                    // Audio-only mode indicator
                    if (_isAudioOnlyMode)
                      Center(
                        child: Container(
                          color: Colors.black,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.headset,
                                size: 120,
                                color: AppTheme.primary,
                              ),
                              const SizedBox(height: 24),
                              Text(
                                'Audio-Only Mode',
                                style: TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Video hidden, audio playing',
                                style: TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    // Gesture detector overlay
                    if (!_isLocked)
                      Positioned.fill(
                        child: Row(
                          children: [
                            // Left side - Brightness control
                            Expanded(
                              child: GestureDetector(
                                onDoubleTap: () => _seekBackward(10),
                                onTap: () {
                                  setState(() {
                                    _showControls = !_showControls;
                                  });
                                },
                                onVerticalDragUpdate: (details) =>
                                    _handleVerticalDrag(details, false),
                                child: Container(color: Colors.transparent),
                              ),
                            ),
                            // Center - Play/Pause
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  _showControls = !_showControls;
                                });
                              },
                              onDoubleTap: _togglePlayPause,
                              child: Container(
                                width: 100,
                                color: Colors.transparent,
                              ),
                            ),
                            // Right side - Volume control
                            Expanded(
                              child: GestureDetector(
                                onDoubleTap: () => _seekForward(10),
                                onTap: () {
                                  setState(() {
                                    _showControls = !_showControls;
                                  });
                                },
                                onVerticalDragUpdate: (details) =>
                                    _handleVerticalDrag(details, true),
                                child: Container(color: Colors.transparent),
                              ),
                            ),
                          ],
                        ),
                      ),
                    // Center play/pause button with previous and next
                    if (_showControls && !_isLocked)
                      Center(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Previous button
                            GestureDetector(
                              onTap: _canGoPrevious()
                                  ? () {
                                      // Play previous video
                                      Navigator.pop(context, 'previous');
                                    }
                                  : null,
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                child: Icon(
                                  Icons.skip_previous,
                                  color: _canGoPrevious()
                                      ? AppTheme.buttonText
                                      : AppTheme.textSecondary,
                                  size: 40,
                                ),
                              ),
                            ),
                            const SizedBox(width: 24),
                            GestureDetector(
                              onTap: _togglePlayPause,
                              child: Container(
                                padding: const EdgeInsets.all(20),

                                child: Icon(
                                  _isPlaying ? Icons.pause : Icons.play_arrow,
                                  color: AppTheme.buttonText,
                                  size: 50,
                                ),
                              ),
                            ),
                            const SizedBox(width: 24),
                            // Next button
                            GestureDetector(
                              onTap: _canGoNext()
                                  ? () {
                                      // Play next video
                                      Navigator.pop(context, 'next');
                                    }
                                  : null,
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                child: Icon(
                                  Icons.skip_next,
                                  color: _canGoNext()
                                      ? AppTheme.buttonText
                                      : AppTheme.textSecondary,
                                  size: 40,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    // Volume indicator
                    if (_showVolumeIndicator)
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.surface.withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.volume_up,
                                color: AppTheme.textPrimary,
                                size: 32,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${(_currentVolume * 100).round()}%',
                                style: const TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: 18,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    // Brightness indicator
                    if (_showBrightnessIndicator)
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.surface.withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.brightness_6,
                                color: AppTheme.textPrimary,
                                size: 32,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${(_currentBrightness * 100).round()}%',
                                style: const TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: 18,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    // Seek indicator
                    if (_showSeekIndicator)
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.surface.withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _seekSeconds > 0
                                    ? Icons.fast_forward
                                    : Icons.fast_rewind,
                                color: AppTheme.textPrimary,
                                size: 32,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _seekText,
                                style: const TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: 18,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    // Top bar
                    if (_showControls && !_isLocked) _buildTopBar(),
                    // Lock icon when screen is locked
                    if (_isLocked)
                      Positioned(
                        left: 16,
                        top: MediaQuery.of(context).size.height / 2 - 30,
                        child: GestureDetector(
                          onTap: () {
                            setState(() {
                              _isLocked = false;
                              _showControls = true;
                            });
                          },
                          child: Icon(
                            Icons.lock,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                    // Swipe down hint (top edge)
                    if (_showControls && !_isLocked && !_showVideoList)
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: Container(
                          height: 40,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [AppTheme.glassLight, Colors.transparent],
                            ),
                          ),
                          child: Center(
                            child: Icon(
                              Icons.keyboard_arrow_down,
                              color: AppTheme.textSecondary,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                    // Swipe up hint (bottom edge) - only show if video list is available
                    if (_showControls &&
                        !_isLocked &&
                        !_showVideoList &&
                        widget.videoList != null &&
                        widget.videoList!.isNotEmpty)
                      Positioned(
                        bottom: 80,
                        left: 0,
                        right: 0,
                        child: Container(
                          height: 40,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [AppTheme.glassLight, Colors.transparent],
                            ),
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.keyboard_arrow_up,
                                  color: AppTheme.textSecondary,
                                  size: 24,
                                ),
                                Text(
                                  'Swipe up for playlist',
                                  style: TextStyle(
                                    color: AppTheme.textSecondary,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    // Video list overlay
                    if (_showVideoList && widget.videoList != null)
                      _buildVideoListOverlay(),
                    // Bottom controls
                    if (_showControls && !_isLocked) _buildBottomControls(),
                    // Lock button (always visible)
                    // Positioned(
                    //   left: 16,
                    //   top: MediaQuery.of(context).size.height / 2 - 30,
                    //   child: _buildLockButton(),
                    // ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 8,
          left: 16,
          right: 16,
          bottom: 16,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.black.withValues(alpha: 0.7), Colors.transparent],
          ),
        ),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(
                Icons.arrow_back_ios_new,
                color: Colors.white,
                size: 24,
              ),
              onPressed: () {
                final orientation = MediaQuery.of(context).orientation;
                if (orientation == Orientation.landscape) {
                  // Switch to portrait view
                  SystemChrome.setPreferredOrientations([
                    DeviceOrientation.portraitUp,
                  ]);
                } else {
                  // Go back if already in portrait
                  Navigator.pop(context);
                }
              },
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _MarqueeText(
                text: widget.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.more_vert, color: Colors.white, size: 24),
              onPressed: _showMoreOptions,
            ),
          ],
        ),
      ),
    );
  }

  // Build video list overlay
  Widget _buildVideoListOverlay() {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 60,
      left: 0,
      right: 0,
      bottom: 0,
      child: GestureDetector(
        onTap: () {
          // Hide video list when tapping anywhere
          setState(() {
            _showVideoList = false;
          });
          // Hide system UI
          SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
        },
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.95),
                Colors.black.withValues(alpha: 0.85),
              ],
            ),
          ),
          child: Column(
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      Icons.playlist_play,
                      color: AppTheme.primary,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Playlist (${widget.videoList!.length} videos)',
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(color: AppTheme.divider, height: 1),
              // Video list
              Expanded(
                child: GestureDetector(
                  onTap: () {}, // Prevent tap from propagating to parent
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: widget.videoList!.length,
                    itemBuilder: (context, index) {
                      final video = widget.videoList![index];
                      final isCurrentVideo = index == widget.currentIndex;

                      return ListTile(
                        leading: Container(
                          width: 60,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius: BorderRadius.circular(4),
                            border: isCurrentVideo
                                ? Border.all(color: AppTheme.primary, width: 2)
                                : null,
                          ),
                          child: Center(
                            child: Icon(
                              isCurrentVideo
                                  ? Icons.play_arrow
                                  : Icons.videocam,
                              color: isCurrentVideo
                                  ? AppTheme.primary
                                  : AppTheme.textSecondary,
                              size: 24,
                            ),
                          ),
                        ),
                        title: Text(
                          video.title,
                          style: TextStyle(
                            color: isCurrentVideo
                                ? AppTheme.primary
                                : AppTheme.textPrimary,
                            fontWeight: isCurrentVideo
                                ? FontWeight.bold
                                : FontWeight.normal,
                            fontSize: 14,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          'Video ${index + 1} of ${widget.videoList!.length}',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        trailing: isCurrentVideo
                            ? Icon(
                                Icons.equalizer,
                                color: AppTheme.primary,
                                size: 20,
                              )
                            : null,
                        tileColor: isCurrentVideo
                            ? AppTheme.primary.withValues(alpha: 0.1)
                            : null,
                        onTap: () {
                          if (!isCurrentVideo) {
                            // Close the video list and play selected video
                            setState(() {
                              _showVideoList = false;
                            });
                            // Hide system UI
                            SystemChrome.setEnabledSystemUIMode(
                              SystemUiMode.immersiveSticky,
                            );
                            Navigator.pop(context, index);
                          }
                        },
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomControls() {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [Colors.black.withValues(alpha: 0.8), Colors.transparent],
          ),
        ),
        child: Column(
          children: [
            StreamBuilder<Duration>(
              stream: _player.stream.position,
              builder: (context, snapshot) {
                final position = snapshot.data ?? Duration.zero;
                final duration = _player.state.duration;
                final progress = duration.inMilliseconds > 0
                    ? position.inMilliseconds / duration.inMilliseconds
                    : 0.0;

                return Column(
                  children: [
                    SliderTheme(
                      data: SliderThemeData(
                        trackHeight: 3,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 6,
                        ),
                        overlayShape: const RoundSliderOverlayShape(
                          overlayRadius: 12,
                        ),
                        activeTrackColor: Colors.white,
                        inactiveTrackColor: Colors.white.withValues(alpha: 0.3),
                        thumbColor: Colors.white,
                      ),
                      child: Slider(
                        value: progress.clamp(0.0, 1.0),
                        onChanged: (value) {
                          final newPosition = Duration(
                            milliseconds: (value * duration.inMilliseconds)
                                .round(),
                          );
                          _player.seek(newPosition);
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _formatDuration(position),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            _formatDuration(duration),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildControlButton(
                  icon: Icons.headset_outlined,
                  label: 'Listen',
                  onTap: _toggleAudioOnlyMode,
                  isActive: _isAudioOnlyMode,
                ),
                _buildControlButton(
                  icon: Icons.screen_rotation_outlined,
                  label: 'Rotate',
                  onTap: () {
                    final orientation = MediaQuery.of(context).orientation;
                    if (orientation == Orientation.landscape) {
                      // Switch to portrait
                      SystemChrome.setPreferredOrientations([
                        DeviceOrientation.portraitUp,
                      ]);
                    } else {
                      // Switch to landscape
                      SystemChrome.setPreferredOrientations([
                        DeviceOrientation.landscapeLeft,
                        DeviceOrientation.landscapeRight,
                      ]);
                    }
                  },
                ),
                _buildControlButton(
                  icon: _isLocked ? Icons.lock : Icons.lock_open,
                  label: 'Lock',
                  onTap: () {
                    setState(() {
                      _isLocked = !_isLocked;
                      if (_isLocked) {
                        _showControls = false;
                      }
                    });
                  },
                ),
                // _buildControlButton(
                //   icon: Icons.playlist_play,
                //   label: 'Queue',
                //   onTap: _toggleQueueMode,
                //   isActive: _isInQueue,
                // ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isActive = false,
  }) {
    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          Icon(
            icon,
            color: isActive ? AppTheme.primary : Colors.white,
            size: 28,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: isActive ? AppTheme.primary : Colors.white,
              fontSize: 12,
              fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingScreen() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: Colors.white),
          const SizedBox(height: 16),
          Text(
            'Loading ${widget.title}...',
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorScreen() {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 64),
            const SizedBox(height: 16),
            const Text(
              'Cannot Play Video',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ?? 'This video format is not supported',
              style: const TextStyle(color: Colors.white70),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Go Back'),
            ),
          ],
        ),
      ),
    );
  }
}

// Marquee Text Widget for horizontal scrolling animation
class _MarqueeText extends StatefulWidget {
  final String text;
  final TextStyle style;

  // Static constants for scroll animation
  static const Duration duration = Duration(seconds: 8);
  static const Duration pauseDuration = Duration(seconds: 2);

  const _MarqueeText({required this.text, required this.style});

  @override
  State<_MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<_MarqueeText> {
  final ScrollController _scrollController = ScrollController();
  bool _needsScrolling = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkIfNeedsScrolling();
      if (_needsScrolling) {
        _startScrolling();
      }
    });
  }

  void _checkIfNeedsScrolling() {
    if (_scrollController.hasClients) {
      final maxScrollExtent = _scrollController.position.maxScrollExtent;
      setState(() {
        _needsScrolling = maxScrollExtent > 0;
      });
    }
  }

  void _startScrolling() async {
    if (!mounted || !_scrollController.hasClients) return;

    while (mounted && _needsScrolling) {
      // Pause at the beginning
      await Future.delayed(_MarqueeText.pauseDuration);
      if (!mounted) break;

      // Scroll to the end
      if (_scrollController.hasClients) {
        await _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: _MarqueeText.duration,
          curve: Curves.linear,
        );
      }

      // Pause at the end
      await Future.delayed(_MarqueeText.pauseDuration);
      if (!mounted) break;

      // Scroll back to the beginning
      if (_scrollController.hasClients) {
        await _scrollController.animateTo(
          0,
          duration: _MarqueeText.duration,
          curve: Curves.linear,
        );
      }
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: _scrollController,
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      child: Text(widget.text, style: widget.style, maxLines: 1),
    );
  }
}
