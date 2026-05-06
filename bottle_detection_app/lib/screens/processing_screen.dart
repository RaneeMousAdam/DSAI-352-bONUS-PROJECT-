import 'package:flutter/material.dart';
import '../services/video_annotator.dart';
import 'results_screen.dart';

class ProcessingScreen extends StatefulWidget {
  final String videoPath;

  const ProcessingScreen({super.key, required this.videoPath});

  @override
  State<ProcessingScreen> createState() => _ProcessingScreenState();
}

class _ProcessingScreenState extends State<ProcessingScreen>
    with SingleTickerProviderStateMixin {
  int _currentFrame = 0;
  int _totalFrames = 1;
  String _statusText = 'Initialising…';
  bool _hasError = false;
  String _errorMessage = '';

  late AnimationController _shimmerCtrl;

  @override
  void initState() {
    super.initState();
    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
    _startProcessing();
  }

  @override
  void dispose() {
    _shimmerCtrl.dispose();
    super.dispose();
  }

  Future<void> _startProcessing() async {
    try {
      final annotator = VideoAnnotator(
        onProgress: (current, total, status) {
          if (mounted) {
            setState(() {
              _currentFrame = current;
              _totalFrames = total;
              _statusText = status;
            });
          }
        },
      );

      final result = await annotator.process(widget.videoPath);

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => ResultsScreen(result: result),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _hasError = true;
          _errorMessage = e.toString();
        });
      }
    }
  }

  double get _progress =>
      _totalFrames > 0 ? (_currentFrame / _totalFrames).clamp(0.0, 1.0) : 0.0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0A0E1A),
              Color(0xFF0D1B2A),
              Color(0xFF11212D),
            ],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: _hasError ? _buildError() : _buildProgress(),
          ),
        ),
      ),
    );
  }

  Widget _buildProgress() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Animated processing icon
        AnimatedBuilder(
          animation: _shimmerCtrl,
          builder: (_, child) {
            return Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: SweepGradient(
                  startAngle: 0,
                  endAngle: 6.28,
                  transform: GradientRotation(_shimmerCtrl.value * 6.28),
                  colors: const [
                    Color(0xFF00D4FF),
                    Color(0xFF0095E8),
                    Color(0xFF001A2E),
                    Color(0xFF00D4FF),
                  ],
                ),
              ),
              padding: const EdgeInsets.all(4),
              child: Container(
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFF0A0E1A),
                ),
                child: const Icon(
                  Icons.model_training_rounded,
                  color: Color(0xFF00D4FF),
                  size: 56,
                ),
              ),
            );
          },
        ),

        const SizedBox(height: 40),

        const Text(
          'Analysing Video',
          style: TextStyle(
            color: Colors.white,
            fontSize: 26,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),

        const SizedBox(height: 10),

        Text(
          _statusText,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFF00D4FF),
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),

        const SizedBox(height: 40),

        // Progress bar
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LinearProgressIndicator(
            value: _progress,
            minHeight: 10,
            backgroundColor: const Color(0xFF1C3347),
            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF00D4FF)),
          ),
        ),

        const SizedBox(height: 14),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Frame $_currentFrame / $_totalFrames',
              style: const TextStyle(color: Color(0xFF7A8FA6), fontSize: 13),
            ),
            Text(
              '${(_progress * 100).toStringAsFixed(0)}%',
              style: const TextStyle(
                  color: Color(0xFF00D4FF),
                  fontSize: 13,
                  fontWeight: FontWeight.w600),
            ),
          ],
        ),

        const SizedBox(height: 48),

        // Info cards
        Row(
          children: [
            _InfoCard(
              icon: Icons.memory_rounded,
              title: 'TFLite',
              subtitle: '320×320 input',
            ),
            const SizedBox(width: 12),
            _InfoCard(
              icon: Icons.offline_bolt_rounded,
              title: 'On-Device',
              subtitle: 'No internet',
            ),
          ],
        ),

        const SizedBox(height: 24),

        const Text(
          'Please keep the app open.\nProcessing runs in the background.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Color(0xFF4A6074),
            fontSize: 13,
            height: 1.6,
          ),
        ),
      ],
    );
  }

  Widget _buildError() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF1A0A0A),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.red.withOpacity(0.4), width: 2),
          ),
          child: const Icon(Icons.error_outline_rounded,
              color: Colors.red, size: 56),
        ),
        const SizedBox(height: 24),
        const Text(
          'Processing Failed',
          style: TextStyle(
              color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF1C0D0D),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.red.withOpacity(0.2)),
          ),
          child: Text(
            _errorMessage,
            style: const TextStyle(color: Color(0xFFCC6666), fontSize: 13),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 32),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: OutlinedButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back_rounded),
            label: const Text('Go Back'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF00D4FF),
              side: const BorderSide(color: Color(0xFF00D4FF)),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _InfoCard(
      {required this.icon, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF0D1B2A),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF1C3347)),
        ),
        child: Row(
          children: [
            Icon(icon, color: const Color(0xFF00D4FF), size: 22),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
                Text(subtitle,
                    style: const TextStyle(
                        color: Color(0xFF7A8FA6), fontSize: 11)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
