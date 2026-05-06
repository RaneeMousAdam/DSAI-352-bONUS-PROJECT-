import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'dart:io';
import '../services/video_annotator.dart';

class ResultsScreen extends StatefulWidget {
  final AnnotationResult result;
  const ResultsScreen({super.key, required this.result});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen>
    with TickerProviderStateMixin {
  VideoPlayerController? _videoController;
  bool _videoInitialized = false;
  late AnimationController _scoreAnim;
  late Animation<double> _scoreFade;

  @override
  void initState() {
    super.initState();
    _scoreAnim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800))
      ..forward();
    _scoreFade = CurvedAnimation(parent: _scoreAnim, curve: Curves.easeOut);
    _initVideo();
  }

  Future<void> _initVideo() async {
    final file = File(widget.result.outputVideoPath);
    if (!file.existsSync()) return;
    _videoController = VideoPlayerController.file(file);
    await _videoController!.initialize();
    _videoController!.addListener(() { if (mounted) setState(() {}); });
    if (mounted) setState(() => _videoInitialized = true);
  }

  @override
  void dispose() {
    _videoController?.dispose();
    _scoreAnim.dispose();
    super.dispose();
  }

  void _togglePlay() {
    if (_videoController == null) return;
    _videoController!.value.isPlaying
        ? _videoController!.pause()
        : _videoController!.play();
    setState(() {});
  }

  String _ordinal(int rank) {
    if (rank == 1) return '1st';
    if (rank == 2) return '2nd';
    if (rank == 3) return '3rd';
    return '${rank}th';
  }

  @override
  Widget build(BuildContext context) {
    final scoring = widget.result.scoringResult;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0A0E1A), Color(0xFF0D1B2A), Color(0xFF11212D)],
          ),
        ),
        child: SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverAppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
                title: const Text('Results',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // Score card
                    FadeTransition(
                      opacity: _scoreFade,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(28),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF0B3D5E), Color(0xFF072A42)],
                          ),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: const Color(0xFF00D4FF).withOpacity(0.3), width: 1.5),
                        ),
                        child: Column(
                          children: [
                            const Text('🏆', style: TextStyle(fontSize: 48)),
                            const SizedBox(height: 10),
                            Text('${scoring.totalScore} / ${scoring.totalBottles}',
                                style: const TextStyle(color: Colors.white, fontSize: 54, fontWeight: FontWeight.w800, letterSpacing: -2)),
                            const Text('Bottles Hit',
                                style: TextStyle(color: Color(0xFF00D4FF), fontSize: 16, fontWeight: FontWeight.w500)),
                            const SizedBox(height: 16),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: scoring.totalBottles > 0
                                    ? scoring.totalScore / scoring.totalBottles
                                    : 0,
                                minHeight: 8,
                                backgroundColor: const Color(0xFF1C3347),
                                valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF00D4FF)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Hit Order
                    if (scoring.hitOrder.isNotEmpty) ...[
                      const Text('Hit Order',
                          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 12),
                      ...scoring.hitOrder.map((hit) => _HitOrderRow(
                            rank: hit.rank,
                            bottleId: hit.bottleId,
                            frameIndex: hit.frameIndex,
                            ordinal: _ordinal(hit.rank),
                          )),
                    ],
                    const SizedBox(height: 20),

                    // Video Player
                    const Text('Annotated Video',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFF1C3347)),
                      ),
                      clipBehavior: Clip.hardEdge,
                      child: _videoInitialized && _videoController != null
                          ? Column(
                              children: [
                                AspectRatio(
                                  aspectRatio: _videoController!.value.aspectRatio,
                                  child: VideoPlayer(_videoController!),
                                ),
                                VideoProgressIndicator(_videoController!,
                                    allowScrubbing: true,
                                    colors: const VideoProgressColors(
                                        playedColor: Color(0xFF00D4FF),
                                        backgroundColor: Color(0xFF1C3347),
                                        bufferedColor: Color(0xFF2A4A5E))),
                                Container(
                                  color: const Color(0xFF0D1B2A),
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  child: Row(
                                    children: [
                                      IconButton(
                                        icon: Icon(
                                          _videoController!.value.isPlaying
                                              ? Icons.pause_rounded
                                              : Icons.play_arrow_rounded,
                                          color: const Color(0xFF00D4FF), size: 32),
                                        onPressed: _togglePlay,
                                      ),
                                      Expanded(
                                        child: Text(
                                          '${_videoController!.value.position.inSeconds}s / ${_videoController!.value.duration.inSeconds}s',
                                          style: const TextStyle(color: Color(0xFF7A8FA6), fontSize: 13)),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.replay_rounded, color: Color(0xFF7A8FA6), size: 22),
                                        onPressed: () {
                                          _videoController!.seekTo(Duration.zero);
                                          _videoController!.play();
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            )
                          : Container(
                              height: 180,
                              color: const Color(0xFF0D1B2A),
                              child: const Center(
                                child: CircularProgressIndicator(color: Color(0xFF00D4FF)),
                              ),
                            ),
                    ),
                    const SizedBox(height: 20),

                    // Stats row
                    Row(
                      children: [
                        _StatCard(label: 'Total Frames', value: '${widget.result.totalFrames}'),
                        const SizedBox(width: 12),
                        _StatCard(label: 'Bottles Hit', value: '${scoring.totalScore}'),
                        const SizedBox(width: 12),
                        _StatCard(label: 'Total Bottles', value: '${scoring.totalBottles}'),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Try another
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Analyse Another Video'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF00D4FF),
                          side: const BorderSide(color: Color(0xFF00D4FF)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HitOrderRow extends StatelessWidget {
  final int rank;
  final int bottleId;
  final int frameIndex;
  final String ordinal;
  const _HitOrderRow({required this.rank, required this.bottleId, required this.frameIndex, required this.ordinal});

  @override
  Widget build(BuildContext context) {
    final rankColors = [const Color(0xFFFFD700), const Color(0xFFC0C0C0), const Color(0xFFCD7F32)];
    final rankColor = rank <= 3 ? rankColors[rank - 1] : const Color(0xFF7A8FA6);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1B2A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF1C3347)),
      ),
      child: Row(
        children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: rankColor.withOpacity(0.15),
              border: Border.all(color: rankColor.withOpacity(0.5), width: 1.5),
            ),
            child: Center(
              child: Text('$rank', style: TextStyle(color: rankColor, fontWeight: FontWeight.w700, fontSize: 14)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$ordinal hit → Bottle #$bottleId',
                    style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                Text('First fallen at frame $frameIndex',
                    style: const TextStyle(color: Color(0xFF7A8FA6), fontSize: 12)),
              ],
            ),
          ),
          const Text('🍾', style: TextStyle(fontSize: 20)),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  const _StatCard({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: const Color(0xFF0D1B2A),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF1C3347)),
        ),
        child: Column(
          children: [
            Text(value, style: const TextStyle(color: Color(0xFF00D4FF), fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF7A8FA6), fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
