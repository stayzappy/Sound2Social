import 'dart:io';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart';
import '../models/audio_file.dart';
import '../utility_classes_and_methods.dart';
import '../services/audio_player_manager.dart';
import 'package:social_sharing_plus/social_sharing_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';

class AudioListItem extends StatefulWidget {
  final AudioFile audioFile;
  final VoidCallback? onDelete;
  final void Function(String newPath, String newTitle)? onRename;

  const AudioListItem({
    Key? key,
    required this.audioFile,
    this.onDelete,
    this.onRename,
  }) : super(key: key);

  @override
  State<AudioListItem> createState() => _AudioListItemState();
}

class _AudioListItemState extends State<AudioListItem> {
  late final AudioPlayerManager _audioManager;

  @override
  void initState() {
    super.initState();
    _audioManager = AudioPlayerManager();
    _audioManager.addListener(_onManagerUpdate);
  }

  void _onManagerUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _audioManager.removeListener(_onManagerUpdate);
    super.dispose();
  }

  Future<void> _togglePlay() async {
    final isPlaying = _audioManager.currentAudioId == widget.audioFile.id && _audioManager.isPlaying;
    if (isPlaying) {
      await _audioManager.pause();
    } else {
      await _audioManager.play(widget.audioFile.id, widget.audioFile.id);
    }
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Duration _parseDuration(String durationStr) {
    final parts = durationStr.split(':');
    if (parts.length == 2) {
      final minutes = int.tryParse(parts[0]) ?? 0;
      final seconds = int.tryParse(parts[1]) ?? 0;
      return Duration(minutes: minutes, seconds: seconds);
    }
    return Duration.zero;
  }

  Future<void> _renameFile(BuildContext context) async {
    final file = File(widget.audioFile.id);
    final oldPath = file.path;
    final dir = file.parent;
    final ext = oldPath.split('.').last;
    String newName = widget.audioFile.title;
    final controller = TextEditingController(text: newName);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Rename Audio'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: 'New name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text('Rename'),
          ),
        ],
      ),
    );
    if (result != null && result.isNotEmpty && result != widget.audioFile.title) {
      final newPath = dir.path + '/' + result + '.' + ext;
      if (File(newPath).existsSync()) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('A file with that name already exists.')),
        );
        return;
      }
      try {
        await file.rename(newPath);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('File renamed successfully')),
        );
        if (widget.onRename != null) widget.onRename!(newPath, result);
        if (mounted) {
          setState(() {});
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to rename file')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPlaying = _audioManager.currentAudioId == widget.audioFile.id && _audioManager.isPlaying;
    final totalDuration = _audioManager.currentAudioId == widget.audioFile.id && _audioManager.duration != null
        ? _audioManager.duration!
        : _parseDuration(widget.audioFile.duration);
    final currentPosition = _audioManager.currentAudioId == widget.audioFile.id
        ? _audioManager.position
        : Duration.zero;
    final progress = totalDuration.inMilliseconds == 0
        ? 0.0
        : currentPosition.inMilliseconds / totalDuration.inMilliseconds;

    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 40,
              height: 40,
              child: CircularProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                strokeWidth: 3,
                backgroundColor: Theme.of(context).colorScheme.surfaceVariant,
                valueColor: AlwaysStoppedAnimation<Color>(
                  Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
            GestureDetector(
              onTap: _togglePlay,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Theme.of(context).colorScheme.primary.withOpacity(0.15),
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  isPlaying ? Icons.pause : Icons.play_arrow,
                  size: 18,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        title: Text(
          widget.audioFile.title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.primary,
              ),
        ),
        subtitle: Text(
          '${_formatDuration(totalDuration)} • ${widget.audioFile.date}',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey[600]),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: SvgPicture.asset(
                'assets/icons/whatsapp.svg',
                width: 24,
                height: 24,
                color: Theme.of(context).colorScheme.primary,
              ),
              tooltip: 'Share to WhatsApp',
              onPressed: () async {
                await SocialSharingPlus.shareToSocialMedia(
                  SocialPlatform.whatsapp,
                  '', // Optional text message
                  media: widget.audioFile.id,
                  isOpenBrowser: false,
                  onAppNotInstalled: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('WhatsApp is not installed.')),
                    );
                  },
                );
              },
            ),
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert, color: Theme.of(context).colorScheme.primary),
              onSelected: (value) async {
                if (value == 'rename') {
                  await _renameFile(context);
                }
                if (value == 'share') {
                  final filePath = widget.audioFile.id;
                  if (filePath.isNotEmpty) {
                    final params = ShareParams(
                      text: 'Share to friends on WhatsApp or Social Apps!',
                      files: [XFile(filePath)],
                    );
                    final result = await SharePlus.instance.share(params);
                    if (result.status == ShareResultStatus.success) {
                      print('Thanks for sharing!');
                    } else if (result.status == ShareResultStatus.dismissed) {
                      print('User dismissed the share dialog');
                    }
                  }
                }

                if (value == 'delete') {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text('Delete Audio'),
                      content: Text('Are you sure you want to delete this audio file?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: Text('Delete', style: TextStyle(color: Colors.red)),
                        ),
                      ],
                    ),
                  );

                  if (confirm == true) {
                    try {
                      await FileManager.deleteConvertedFile(widget.audioFile.id);
                      widget.onDelete?.call();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('File deleted successfully')),
                      );
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Failed to delete file')),
                      );
                    }
                  }
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(value: 'rename', child: Text('Rename')),
                PopupMenuItem(value: 'share', child: Text('Share')),
                PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
