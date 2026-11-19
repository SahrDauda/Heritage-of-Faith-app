import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_typography.dart';

/// Unified 16:9 VidMate-style in-card player shared across Home, Live, and Video screens.
/// Keeps the underlying video stream mounted so toggling Audio <-> Video is instant,
/// auto-hides HUD controls after 3 seconds of active video playback, and never uses
/// blurs or gradients.
class InCardMediaPlayer extends StatefulWidget {
  final YoutubePlayerController? youtubeController;
  final Widget? youtubePlayerWidget;
  final String thumbnailUrl;
  final String videoBadgeLabel;
  final String audioBadgeLabel;
  final bool showLiveDot;
  final bool isAudioMode;
  final bool isPlaying;
  final bool isBuffering;
  final String? errorMessage;
  final bool expandToFill;
  final bool isMuted;
  final double playbackRate;
  final Duration position;
  final Duration duration;
  final String fallbackLabel;
  final VoidCallback onTogglePlayPause;
  final ValueChanged<int> onSeekRelative;
  final ValueChanged<double> onSeekTo;
  final VoidCallback onCyclePlaybackRate;
  final VoidCallback onToggleMute;
  final VoidCallback onToggleAudioMode;
  final VoidCallback? onMinimize;
  final VoidCallback? onFullscreen;

  const InCardMediaPlayer({
    super.key,
    required this.youtubeController,
    this.youtubePlayerWidget,
    required this.thumbnailUrl,
    required this.videoBadgeLabel,
    required this.audioBadgeLabel,
    this.showLiveDot = false,
    required this.isAudioMode,
    required this.isPlaying,
    this.isBuffering = false,
    this.errorMessage,
    this.expandToFill = false,
    required this.isMuted,
    required this.playbackRate,
    required this.position,
    required this.duration,
    this.fallbackLabel = 'VIDEO MESSAGE',
    required this.onTogglePlayPause,
    required this.onSeekRelative,
    required this.onSeekTo,
    required this.onCyclePlaybackRate,
    required this.onToggleMute,
    required this.onToggleAudioMode,
    this.onMinimize,
    this.onFullscreen,
  });

  @override
  State<InCardMediaPlayer> createState() => _InCardMediaPlayerState();
}

class _InCardMediaPlayerState extends State<InCardMediaPlayer> {
  bool _showHud = true;
  Timer? _hudHideTimer;
  double? _dragSeconds;

  @override
  void initState() {
    super.initState();
    _syncAutoHideTimer();
  }

  @override
  void didUpdateWidget(covariant InCardMediaPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.youtubeController != oldWidget.youtubeController) {
      _dragSeconds = null;
    }
    if (widget.isAudioMode && !oldWidget.isAudioMode) {
      _hudHideTimer?.cancel();
      _showHud = true;
    } else if (!widget.isPlaying && oldWidget.isPlaying) {
      _hudHideTimer?.cancel();
      _showHud = true;
    } else if (widget.isPlaying && !oldWidget.isPlaying && !widget.isAudioMode) {
      _scheduleHudAutoHide();
    }
  }

  @override
  void dispose() {
    _hudHideTimer?.cancel();
    super.dispose();
  }

  void _syncAutoHideTimer() {
    if (widget.isPlaying && !widget.isAudioMode && _showHud) {
      _scheduleHudAutoHide();
    } else {
      _hudHideTimer?.cancel();
    }
  }

  void _scheduleHudAutoHide() {
    _hudHideTimer?.cancel();
    if (!widget.isPlaying || widget.isAudioMode) return;
    _hudHideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && widget.isPlaying && !widget.isAudioMode) {
        setState(() => _showHud = false);
      }
    });
  }

  void _onStageTap() {
    setState(() => _showHud = !_showHud);
    if (_showHud) {
      _scheduleHudAutoHide();
    } else {
      _hudHideTimer?.cancel();
    }
  }

  String get _rateLabel {
    if (widget.playbackRate == 1.0) return '1x';
    if (widget.playbackRate == 1.5) return '1.5x';
    if (widget.playbackRate == 2.0) return '2x';
    return '${widget.playbackRate}x';
  }

  String _formatDuration(Duration d) {
    final totalSeconds = d.inSeconds.clamp(0, 86400);
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final secStr = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      final minStr = minutes.toString().padLeft(2, '0');
      return '$hours:$minStr:$secStr';
    }
    return '$minutes:$secStr';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;
    final maxSec = widget.duration.inSeconds > 0 ? widget.duration.inSeconds.toDouble() : 1926.0;
    final curSec = (_dragSeconds ?? widget.position.inSeconds.toDouble()).clamp(0.0, maxSec);
    final displayedPosition = Duration(seconds: curSec.round());
    final hudVisible = _showHud ||
        !widget.isPlaying ||
        widget.isAudioMode ||
        widget.isBuffering ||
        widget.errorMessage != null ||
        _dragSeconds != null;
    final badgeText = widget.isAudioMode ? widget.audioBadgeLabel : widget.videoBadgeLabel;

    final stage = Stack(
      fit: StackFit.expand,
      children: [
        // 1. Underlying Video Stage (unmounted in Audio Mode so WebView never steals audio focus)
        if (!widget.isAudioMode && widget.youtubePlayerWidget != null)
          widget.youtubePlayerWidget!
        else if (!widget.isAudioMode && widget.youtubeController != null)
          YoutubePlayer(
            controller: widget.youtubeController!,
            showVideoProgressIndicator: false,
          )
        else
          Container(
            color: colors.brandDark,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(LucideIcons.tv, color: Colors.white, size: 34),
                  const SizedBox(height: 6),
                  Text(
                    widget.fallbackLabel,
                    style: AppTypography.labelSmall(
                      color: Colors.white,
                      weight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),

        // 2. Audio Artwork Stage (covers video surface without layout jumps or center text collisions)
        if (widget.isAudioMode)
          Container(
            color: AppColors.darkBg,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (widget.thumbnailUrl.isNotEmpty)
                  Opacity(
                    opacity: 0.28,
                    child: Image.network(
                      widget.thumbnailUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                if (widget.errorMessage != null &&
                    widget.errorMessage!.isNotEmpty)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 48,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.darkBg.withValues(alpha: 0.9),
                        borderRadius: AppRadii.borderSm,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Text(
                        widget.errorMessage!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppTypography.caption(color: Colors.white),
                      ),
                    ),
                  )
                else if (widget.isBuffering)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 48,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.darkBg.withValues(alpha: 0.8),
                          borderRadius: AppRadii.borderSm,
                        ),
                        child: Text(
                          'Loading audio...',
                          style: AppTypography.caption(color: Colors.white),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // 3. Full-surface opaque tap shield over WebView so single tap reliably toggles HUD
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _onStageTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              color: hudVisible
                  ? Colors.black.withValues(alpha: widget.isAudioMode ? 0.35 : 0.45)
                  : Colors.transparent,
            ),
          ),

          // 4. Top Bar: Optional Minimize + Left Status Pill + Right Speed/Mute/Audio Switch
          Positioned(
            top: 2,
            left: widget.onMinimize != null ? 0 : 8,
            right: 4,
            child: Row(
              children: [
                if (widget.onMinimize != null && hudVisible)
                  IconButton(
                    tooltip: 'Minimize',
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: const Icon(LucideIcons.chevronDown, color: Colors.white, size: 22),
                    onPressed: () {
                      _scheduleHudAutoHide();
                      widget.onMinimize!();
                    },
                  ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: widget.isAudioMode
                              ? AppColors.lightBrand
                              : (widget.showLiveDot ? AppColors.lightError : AppColors.lightBrand),
                          borderRadius: AppRadii.borderSm,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.showLiveDot) ...[
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 4),
                            ] else if (widget.isAudioMode) ...[
                              const Icon(LucideIcons.audioLines, size: 12, color: Colors.white),
                              const SizedBox(width: 4),
                            ],
                            Flexible(
                              child: Text(
                                badgeText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.caption(
                                  color: Colors.white,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (hudVisible) ...[
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: () {
                      widget.onCyclePlaybackRate();
                      _scheduleHudAutoHide();
                    },
                    child: Text(
                      _rateLabel,
                      style: AppTypography.labelSmall(
                        color: Colors.white,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: widget.isMuted ? 'Unmute' : 'Mute',
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: Icon(
                      widget.isMuted ? LucideIcons.volumeX : LucideIcons.volume2,
                      color: Colors.white,
                      size: 18,
                    ),
                    onPressed: () {
                      widget.onToggleMute();
                      _scheduleHudAutoHide();
                    },
                  ),
                ],
                IconButton(
                  tooltip: widget.isAudioMode ? 'Switch to Video' : 'Switch to Audio',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: widget.isAudioMode
                          ? colors.accentFill
                          : AppColors.darkBg.withValues(alpha: 0.75),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      widget.isAudioMode ? LucideIcons.video : LucideIcons.headphones,
                      color: widget.isAudioMode ? colors.accentDarkText : Colors.white,
                      size: 17,
                    ),
                  ),
                  onPressed: widget.onToggleAudioMode,
                ),
              ],
            ),
          ),

          // 5. Center Frameless VidMate Controls (-15s | Play/Pause | +15s)
          if (hudVisible)
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Rewind 15s',
                    iconSize: 28,
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: const Icon(LucideIcons.rotateCcw, color: Colors.white, size: 26),
                    onPressed: () {
                      widget.onSeekRelative(-15);
                      _scheduleHudAutoHide();
                    },
                  ),
                  const SizedBox(width: 24),
                  IconButton(
                    tooltip: widget.isPlaying ? 'Pause' : 'Play',
                    iconSize: 42,
                    constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
                    icon: Icon(
                      widget.isPlaying ? LucideIcons.pause : LucideIcons.play,
                      color: Colors.white,
                      size: 40,
                    ),
                    onPressed: () {
                      widget.onTogglePlayPause();
                      _scheduleHudAutoHide();
                    },
                  ),
                  const SizedBox(width: 24),
                  IconButton(
                    tooltip: 'Forward 15s',
                    iconSize: 28,
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: const Icon(LucideIcons.rotateCw, color: Colors.white, size: 26),
                    onPressed: () {
                      widget.onSeekRelative(15);
                      _scheduleHudAutoHide();
                    },
                  ),
                ],
              ),
            ),

          // 6. Bottom Bar: Elapsed + Scrubber + Duration + Optional Fullscreen
          if (hudVisible)
            Positioned(
              left: 10,
              right: 4,
              bottom: 0,
              child: Row(
                children: [
                  Text(
                    _formatDuration(displayedPosition),
                    style: AppTypography.caption(
                      color: Colors.white,
                      weight: FontWeight.w600,
                    ),
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 3,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                        activeTrackColor: colors.brand,
                        inactiveTrackColor: Colors.white30,
                        thumbColor: colors.brand,
                      ),
                      child: Slider(
                        value: curSec,
                        min: 0.0,
                        max: maxSec,
                        onChangeStart: (val) {
                          _hudHideTimer?.cancel();
                          setState(() => _dragSeconds = val);
                        },
                        onChanged: (val) {
                          setState(() => _dragSeconds = val);
                        },
                        onChangeEnd: (val) {
                          setState(() => _dragSeconds = null);
                          widget.onSeekTo(val);
                          _scheduleHudAutoHide();
                        },
                      ),
                    ),
                  ),
                  Text(
                    _formatDuration(widget.duration),
                    style: AppTypography.caption(
                      color: Colors.white,
                      weight: FontWeight.w600,
                    ),
                  ),
                  if (widget.onFullscreen != null)
                    IconButton(
                      tooltip: widget.expandToFill ? 'Exit Full Screen' : 'Full Screen',
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      icon: Icon(
                        widget.expandToFill ? LucideIcons.minimize : LucideIcons.maximize,
                        color: Colors.white,
                        size: 18,
                      ),
                      onPressed: widget.onFullscreen,
                    ),
                ],
              ),
            ),
        ],
      );
    if (widget.expandToFill) {
      return SizedBox.expand(child: stage);
    }
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: stage,
    );
  }
}
