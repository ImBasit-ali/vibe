import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Equalizer band settings (stored as 0-100 values, can be converted to -12 to +12 dB)
class EqualizerSettings {
  final double bass; // 60Hz (0-100)
  final double midBass; // 230Hz (0-100)
  final double mid; // 910Hz (0-100)
  final double midTreble; // 3.6kHz (0-100)
  final double treble; // 14kHz (0-100)
  
  // Audio effects (0-100)
  final double bassBoost; // Bass enhancement (0-100)
  final double reverb; // Echo/reverb effect (0-100)
  
  // Preset name (null for custom)
  final String? presetName;

  const EqualizerSettings({
    this.bass = 50,
    this.midBass = 50,
    this.mid = 50,
    this.midTreble = 50,
    this.treble = 50,
    this.bassBoost = 0,
    this.reverb = 0,
    this.presetName,
  });

  /// Convert 0-100 scale to -12 to +12 dB for display
  static double toDecibels(double value) {
    return ((value - 50) / 50) * 12;
  }

  /// Get gain values in dB
  Map<String, double> get gainsInDb => {
        'bass': toDecibels(bass),
        'midBass': toDecibels(midBass),
        'mid': toDecibels(mid),
        'midTreble': toDecibels(midTreble),
        'treble': toDecibels(treble),
      };
  
  /// Get effect values (0-1 scale)
  Map<String, double> get effects => {
        'bassBoost': bassBoost / 100,
        'reverb': reverb / 100,
      };

  EqualizerSettings copyWith({
    double? bass,
    double? midBass,
    double? mid,
    double? midTreble,
    double? treble,
    double? bassBoost,
    double? reverb,
    String? presetName,
  }) {
    return EqualizerSettings(
      bass: bass ?? this.bass,
      midBass: midBass ?? this.midBass,
      mid: mid ?? this.mid,
      midTreble: midTreble ?? this.midTreble,
      treble: treble ?? this.treble,
      bassBoost: bassBoost ?? this.bassBoost,
      reverb: reverb ?? this.reverb,
      presetName: presetName ?? this.presetName,
    );
  }

  /// Save to SharedPreferences
  Future<void> save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('eq_bass', bass);
      await prefs.setDouble('eq_midBass', midBass);
      await prefs.setDouble('eq_mid', mid);
      await prefs.setDouble('eq_midTreble', midTreble);
      await prefs.setDouble('eq_treble', treble);
      await prefs.setDouble('eq_bassBoost', bassBoost);
      await prefs.setDouble('eq_reverb', reverb);
      if (presetName != null) {
        await prefs.setString('eq_preset', presetName!);
      } else {
        await prefs.remove('eq_preset');
      }
      debugPrint('✓ Equalizer settings saved: Bass=${toDecibels(bass).toStringAsFixed(1)}dB, BassBoost=${bassBoost.toInt()}%, Reverb=${reverb.toInt()}%, Preset=$presetName');
    } catch (e) {
      debugPrint('❌ Failed to save equalizer settings: $e');
    }
  }

  /// Load from SharedPreferences
  static Future<EqualizerSettings> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final bass = prefs.getDouble('eq_bass') ?? 50;
      final midBass = prefs.getDouble('eq_midBass') ?? 50;
      final mid = prefs.getDouble('eq_mid') ?? 50;
      final midTreble = prefs.getDouble('eq_midTreble') ?? 50;
      final treble = prefs.getDouble('eq_treble') ?? 50;
      final bassBoost = prefs.getDouble('eq_bassBoost') ?? 0;
      final reverb = prefs.getDouble('eq_reverb') ?? 0;
      final presetName = prefs.getString('eq_preset');

      debugPrint('✓ Equalizer loaded: Bass=${toDecibels(bass).toStringAsFixed(1)}dB, BassBoost=${bassBoost.toInt()}%, Reverb=${reverb.toInt()}%, Preset=$presetName');

      return EqualizerSettings(
        bass: bass,
        midBass: midBass,
        mid: mid,
        midTreble: midTreble,
        treble: treble,
        bassBoost: bassBoost,
        reverb: reverb,
        presetName: presetName,
      );
    } catch (e) {
      debugPrint('❌ Failed to load equalizer settings: $e');
      return const EqualizerSettings();
    }
  }
  
  /// Preset configurations
  static EqualizerSettings getPreset(String name) {
    switch (name.toLowerCase()) {
      case 'bass boost':
        return const EqualizerSettings(
          bass: 75,
          midBass: 65,
          mid: 50,
          midTreble: 45,
          treble: 40,
          bassBoost: 80,
          reverb: 10,
          presetName: 'Bass Boost',
        );
      case 'dance':
        return const EqualizerSettings(
          bass: 70,
          midBass: 60,
          mid: 50,
          midTreble: 60,
          treble: 70,
          bassBoost: 50,
          reverb: 30,
          presetName: 'Dance',
        );
      case 'pop':
        return const EqualizerSettings(
          bass: 55,
          midBass: 60,
          mid: 65,
          midTreble: 60,
          treble: 55,
          bassBoost: 20,
          reverb: 15,
          presetName: 'Pop',
        );
      case 'rock':
        return const EqualizerSettings(
          bass: 65,
          midBass: 55,
          mid: 45,
          midTreble: 60,
          treble: 70,
          bassBoost: 40,
          reverb: 25,
          presetName: 'Rock',
        );
      case 'classical':
        return const EqualizerSettings(
          bass: 50,
          midBass: 50,
          mid: 50,
          midTreble: 55,
          treble: 60,
          bassBoost: 0,
          reverb: 40,
          presetName: 'Classical',
        );
      case 'jazz':
        return const EqualizerSettings(
          bass: 55,
          midBass: 55,
          mid: 50,
          midTreble: 55,
          treble: 60,
          bassBoost: 15,
          reverb: 35,
          presetName: 'Jazz',
        );
      case 'electronic':
        return const EqualizerSettings(
          bass: 70,
          midBass: 65,
          mid: 50,
          midTreble: 65,
          treble: 70,
          bassBoost: 60,
          reverb: 45,
          presetName: 'Electronic',
        );
      case 'vocal':
        return const EqualizerSettings(
          bass: 45,
          midBass: 50,
          mid: 65,
          midTreble: 70,
          treble: 55,
          bassBoost: 0,
          reverb: 20,
          presetName: 'Vocal',
        );
      default:
        return const EqualizerSettings(presetName: 'Custom');
    }
  }
  
  /// Get list of available presets
  static List<String> get presets => [
    'Bass Boost',
    'Dance',
    'Pop',
    'Rock',
    'Classical',
    'Jazz',
    'Electronic',
    'Vocal',
    'Custom',
  ];
}

/// Provider for equalizer settings
class EqualizerNotifier extends StateNotifier<EqualizerSettings> {
  EqualizerNotifier() : super(const EqualizerSettings()) {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    state = await EqualizerSettings.load();
  }

  /// Update equalizer settings and apply to player
  Future<void> updateSettings(EqualizerSettings newSettings) async {
    state = newSettings;
    await newSettings.save();
    debugPrint('📊 Equalizer settings updated and applied');
  }

  /// Update individual band
  Future<void> updateBand({
    double? bass,
    double? midBass,
    double? mid,
    double? midTreble,
    double? treble,
  }) async {
    final newSettings = state.copyWith(
      bass: bass,
      midBass: midBass,
      mid: mid,
      midTreble: midTreble,
      treble: treble,
    );
    await updateSettings(newSettings);
  }

  /// Reset to default (flat EQ)
  Future<void> reset() async {
    await updateSettings(const EqualizerSettings());
  }
  
  /// Apply a preset
  Future<void> applyPreset(String presetName) async {
    final preset = EqualizerSettings.getPreset(presetName);
    await updateSettings(preset);
    debugPrint('🎵 Applied preset: $presetName');
  }
}

final equalizerProvider = StateNotifierProvider<EqualizerNotifier, EqualizerSettings>((ref) {
  return EqualizerNotifier();
});

/// Provider to track equalizer initialization (loads saved settings)
final equalizerApplierProvider = Provider<bool>((ref) {
  // Watch the equalizer provider to ensure it's initialized
  ref.watch(equalizerProvider);
  return true;
});

