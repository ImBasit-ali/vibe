# Video Format Support

## ✅ Fully Supported Video Formats

Your Vibe app now supports a comprehensive range of video formats across all Android versions:

### **Container Formats:**
- **MP4** (.mp4, .m4v) - MPEG-4 Part 14
- **MKV** (.mkv) - Matroska Video
- **AVI** (.avi) - Audio Video Interleave
- **MOV** (.mov, .qt) - QuickTime Movie
- **WebM** (.webm) - Web Media
- **FLV** (.flv) - Flash Video
- **WMV** (.wmv) - Windows Media Video
- **3GP/3G2** (.3gp, .3g2) - 3GPP Mobile
- **TS/MTS/M2TS** (.ts, .mts, .m2ts) - MPEG Transport Stream
- **VOB** (.vob) - DVD Video Object
- **OGV/OGG** (.ogv, .ogg) - Ogg Video
- **ASF** (.asf) - Advanced Systems Format
- **RMVB/RM** (.rmvb, .rm) - RealMedia
- **DivX/XviD** (.divx, .xvid) - DivX formats

### **Codecs Supported:**
- **Video:** H.264/AVC, H.265/HEVC, VP8, VP9, AV1, MPEG-4, MPEG-2, DivX, XviD, and more
- **Audio:** AAC, MP3, AC3, DTS, Vorbis, Opus, FLAC, PCM, and more

## 🔧 How It Works

### **Automatic Format Detection:**
The app automatically detects the video format and applies the optimal playback strategy:

1. **Standard Formats** (MP4, MOV, MKV, WebM, 3GP, M4V):
   - Hardware-accelerated decoding (fastest)
   - 128MB buffer for optimal performance
   - 150ms initialization
   - Same speed as native players
   - Lower battery consumption
   - Smooth playback

2. **Legacy Formats** (AVI, WMV, FLV, VOB, RM, DivX):
   - Software decoding for compatibility
   - 256MB buffer for smooth playback
   - 800ms initialization
   - Reliable playback across all devices

3. **Fallback Mode:**
   - If initial playback fails, automatically retries with:
     - Forced software decoding
     - Extra large buffer (512MB)
     - Extended wait time (1.8s)
     - Maximum compatibility settings

###Hardware accelerated formats (fast playback):
'mp4', 'mov', 'qt', 'm4v',     // MPEG-4 and QuickTime
'mkv', 'webm',                 // Matroska and WebM
'ts', 'mts', 'm2ts',           // MPEG transport streams
'3gp', '3g2', 'asf',           // Mobile formats

// Software decoded formats (compatibility):
'avi', 'wmv', 'flv',           // Legacy formats
'vob', 'ogv', 'ogg',           // DVD and Ogg
'divx', 'xvid',                // DivX formats
'rm', 'rmvb'                   // RealMedia
'ts', 'mts', 'm2ts',       // MPEG transport streams
'rm', 'rmvb',              // RealMedia
'asf', '3gp', '3g2'        // Mobile/streaming formats
```

## 📱 Android Version Compatibility

**All formats work on:**
- Android 14 (API 34)
- Android 13 (API 33)
- Android 12/12L (API 31-32)
- Android 11 (API 30)
- Android 10 (API 29)
- Android 9 (API 28)
- Android 8.1 (API 27)
- Android 8.0 (API 26)
- Android 7.1 (API 25)
- Android 7.0 (API 24)
- And older versions with proper codec support

## 🎯 Special Notes

### **MOV Files (.mov, .qt, .m4v):**
- **Hardware accelerated** for fast playback on modern Android
- Same performance as MP4 files
- Works on all Android versions
- Properly handles QuickTime codecs
- Supports both H.264 and H.265/HEVC encoded MOV files
- Optimized 128MB buffer for smooth performance

### **MKV Files (.mkv):**
- **Hardware accelerated** for fast playback
- Full support for multiple audio/subtitle tracks
- Handles various codecs within MKV container
- Same speed as MP4 files

### **Legacy Formats (AVI, WMV, FLV):**
- Full backward compatibility
- Automatic codec detection
- Software rendering for stability

## 🚀 Performance Optimization

- **Hardware Acceleration:** Enabled for MP4, MOV, MKV, WebM, 3GP, M4V, and TS formats
- **Software Decoding:** Only for legacy formats (AVI, WMV, FLV, VOB, RM, DivX)
- **Buffer Sizes:**
  - Standard formats (MP4, MOV, MKV): 128MB (optimized for speed)
  - Legacy formats: 256MB (compatibility)
- **Startup Times:**
  - Hardware accelerated: 150ms initialization
  - Software decoded: 800ms initialization
- **GPU Rendering:** Uses `gpu-next` for optimal performance
- **Track Selection:** Automatic video/audio track selection

## 🔍 Troubleshooting

If a video doesn't play:
1. The app will automatically retry with fallback settings
2. Use "Open External" button to use system video player
3. Check if file is corrupted by trying on another device

## 🎬 Media Library

Using:
- **Media Kit** v1.2.6 - Cross-platform video framework
- **libmpv** - Powerful media playback engine
- **FFmpeg** - Comprehensive codec support

This ensures the widest possible format compatibility!
