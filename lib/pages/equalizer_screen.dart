import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/themes.dart';
import '../providers/equalizer_provider.dart';

/// Wrapper widget to use with provider
class EqualizerScreenWithProvider extends ConsumerWidget {
  const EqualizerScreenWithProvider({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(equalizerProvider);
    final notifier = ref.read(equalizerProvider.notifier);

    return EqualizerScreen(
      bass: settings.bass,
      midBass: settings.midBass,
      mid: settings.mid,
      midTreble: settings.midTreble,
      treble: settings.treble,
      bassBoost: settings.bassBoost,
      reverb: settings.reverb,
      presetName: settings.presetName ?? 'Custom',
      onUpdate: (bass, midBass, mid, midTreble, treble, bassBoost, reverb) {
        notifier.updateSettings(settings.copyWith(
          bass: bass,
          midBass: midBass,
          mid: mid,
          midTreble: midTreble,
          treble: treble,
          bassBoost: bassBoost,
          reverb: reverb,
          presetName: 'Custom',
        ));
      },
      onReset: () {
        notifier.reset();
      },
      onPresetSelected: (preset) {
        notifier.applyPreset(preset);
      },
    );
  }
}

class EqualizerScreen extends StatefulWidget {
  final double bass;
  final double midBass;
  final double mid;
  final double midTreble;
  final double treble;
  final double bassBoost;
  final double reverb;
  final String presetName;
  final Function(double, double, double, double, double, double, double) onUpdate;
  final VoidCallback onReset;
  final Function(String) onPresetSelected;

  const EqualizerScreen({
    super.key,
    required this.bass,
    required this.midBass,
    required this.mid,
    required this.midTreble,
    required this.treble,
    required this.bassBoost,
    required this.reverb,
    required this.presetName,
    required this.onUpdate,
    required this.onReset,
    required this.onPresetSelected,
  });

  @override
  State<EqualizerScreen> createState() => _EqualizerScreenState();
}

class _EqualizerScreenState extends State<EqualizerScreen> {
  late double _bass;
  late double _midBass;
  late double _mid;
  late double _midTreble;
  late double _treble;
  late double _bassBoost;
  late double _reverb;

  @override
  void initState() {
    super.initState();
    _bass = widget.bass;
    _midBass = widget.midBass;
    _mid = widget.mid;
    _midTreble = widget.midTreble;
    _treble = widget.treble;
    _bassBoost = widget.bassBoost;
    _reverb = widget.reverb;
  }

  @override
  void didUpdateWidget(EqualizerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Update local state when provider changes (e.g., from reset or preset)
    if (oldWidget.bass != widget.bass ||
        oldWidget.midBass != widget.midBass ||
        oldWidget.mid != widget.mid ||
        oldWidget.midTreble != widget.midTreble ||
        oldWidget.treble != widget.treble ||
        oldWidget.bassBoost != widget.bassBoost ||
        oldWidget.reverb != widget.reverb) {
      setState(() {
        _bass = widget.bass;
        _midBass = widget.midBass;
        _mid = widget.mid;
        _midTreble = widget.midTreble;
        _treble = widget.treble;
        _bassBoost = widget.bassBoost;
        _reverb = widget.reverb;
      });
    }
  }

  // Auto-save whenever a value changes
  void _updateAndSave(
    double bass,
    double midBass,
    double mid,
    double midTreble,
    double treble,
    double bassBoost,
    double reverb,
  ) {
    widget.onUpdate(bass, midBass, mid, midTreble, treble, bassBoost, reverb);
  }

  void _resetToDefault() {
    widget.onReset();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppTheme.bg, AppTheme.surface, AppTheme.card],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0.0, 0.5, 1.0],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // AppBar
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(Icons.arrow_back_ios, color: AppTheme.textPrimary),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Equalizer',
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Adjust sound frequencies in real-time',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              
              // Preset Selector
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.divider),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.music_note, color: AppTheme.primary, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Preset',
                            style: TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: EqualizerSettings.presets.map((preset) {
                            final isSelected = widget.presetName == preset;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(preset),
                                selected: isSelected,
                                onSelected: (_) => widget.onPresetSelected(preset),
                                selectedColor: AppTheme.primary,
                                backgroundColor: AppTheme.card,
                                labelStyle: TextStyle(
                                  color: isSelected ? Colors.white : AppTheme.textPrimary,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 16),
              
              // Audio Effects
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.divider),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.graphic_eq, color: AppTheme.primary, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Audio Effects',
                            style: TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // Bass Boost
                      Row(
                        children: [
                          Icon(Icons.speaker, color: AppTheme.primary, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Bass Boost',
                                      style: TextStyle(
                                        color: AppTheme.textPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    Text(
                                      '${_bassBoost.toInt()}%',
                                      style: TextStyle(
                                        color: AppTheme.primary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    activeTrackColor: AppTheme.primary,
                                    inactiveTrackColor: AppTheme.divider,
                                    thumbColor: AppTheme.primary,
                                    overlayColor: AppTheme.primary.withValues(alpha: 0.2),
                                    trackHeight: 4,
                                  ),
                                  child: Slider(
                                    value: _bassBoost,
                                    min: 0,
                                    max: 100,
                                    onChanged: (value) {
                                      setState(() => _bassBoost = value);
                                      _updateAndSave(_bass, _midBass, _mid, _midTreble, _treble, _bassBoost, _reverb);
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Reverb/Echo
                      Row(
                        children: [
                          Icon(Icons.surround_sound, color: AppTheme.primary, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Reverb / Echo',
                                      style: TextStyle(
                                        color: AppTheme.textPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    Text(
                                      '${_reverb.toInt()}%',
                                      style: TextStyle(
                                        color: AppTheme.primary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    activeTrackColor: AppTheme.primary,
                                    inactiveTrackColor: AppTheme.divider,
                                    thumbColor: AppTheme.primary,
                                    overlayColor: AppTheme.primary.withValues(alpha: 0.2),
                                    trackHeight: 4,
                                  ),
                                  child: Slider(
                                    value: _reverb,
                                    min: 0,
                                    max: 100,
                                    onChanged: (value) {
                                      setState(() => _reverb = value);
                                      _updateAndSave(_bass, _midBass, _mid, _midTreble, _treble, _bassBoost, _reverb);
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Equalizer Visualization
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _buildFrequencySlider('Bass', '60Hz', _bass, (value) {
                            setState(() => _bass = value);
                            _updateAndSave(
                              _bass,
                              _midBass,
                              _mid,
                              _midTreble,
                              _treble,
                              _bassBoost,
                              _reverb,
                            );
                          }),
                          const SizedBox(width: 24),
                          _buildFrequencySlider('Mid-Bass', '230Hz', _midBass, (
                            value,
                          ) {
                            setState(() => _midBass = value);
                            _updateAndSave(
                              _bass,
                              _midBass,
                              _mid,
                              _midTreble,
                              _treble,
                              _bassBoost,
                              _reverb,
                            );
                          }),
                          const SizedBox(width: 24),
                          _buildFrequencySlider('Mid', '910Hz', _mid, (value) {
                            setState(() => _mid = value);
                            _updateAndSave(
                              _bass,
                              _midBass,
                              _mid,
                              _midTreble,
                              _treble,
                              _bassBoost,
                              _reverb,
                            );
                          }),
                          const SizedBox(width: 24),
                          _buildFrequencySlider(
                            'Mid-Treble',
                            '3.6kHz',
                            _midTreble,
                            (value) {
                              setState(() => _midTreble = value);
                              _updateAndSave(
                                _bass,
                                _midBass,
                                _mid,
                                _midTreble,
                                _treble,
                                _bassBoost,
                                _reverb,
                              );
                            },
                          ),
                          const SizedBox(width: 24),
                          _buildFrequencySlider('Treble', '14kHz', _treble, (
                            value,
                          ) {
                            setState(() => _treble = value);
                            _updateAndSave(
                              _bass,
                              _midBass,
                              _mid,
                              _midTreble,
                              _treble,
                              _bassBoost,
                              _reverb,
                            );
                          }),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Bottom Controls
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    // Info text
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.primary.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: AppTheme.primary,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Changes are saved automatically and applied in real-time',
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Reset Button
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: _resetToDefault,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 32,
                            vertical: 16,
                          ),
                          side: BorderSide(color: AppTheme.primary),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.refresh, color: AppTheme.primary),
                            const SizedBox(width: 8),
                            Text(
                              'Reset to Default',
                              style: TextStyle(
                                color: AppTheme.primary,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFrequencySlider(
    String label,
    String frequency,
    double value,
    ValueChanged<double> onChanged,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Value indicator
        Container(
          height: 40,
          width: 60,
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
          ),
          alignment: Alignment.center,
          child: Text(
            value == 50
                ? '0 dB'
                : (value > 50
                      ? '+${(value - 50).toInt()} dB'
                      : '${(value - 50).toInt()} dB'),
            style: TextStyle(
              color: AppTheme.primary,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Vertical slider
        SizedBox(
          height: 300,
          child: RotatedBox(
            quarterTurns: 3,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: AppTheme.primary,
                inactiveTrackColor: AppTheme.divider,
                thumbColor: AppTheme.primary,
                overlayColor: AppTheme.primary.withValues(alpha: 0.2),
                trackHeight: 6,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
              ),
              child: Slider(
                value: value,
                min: 0,
                max: 100,
                onChanged: onChanged,
              ),
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Frequency label
        Text(
          frequency,
          style: TextStyle(
            color: AppTheme.textSecondary,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),

        const SizedBox(height: 4),

        // Band label
        Text(
          label,
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
