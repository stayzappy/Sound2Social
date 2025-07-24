// screens/library_screen.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:realtime_whatsapp_voicenote_maker/recording_event_listener.dart';
import 'package:realtime_whatsapp_voicenote_maker/utility_classes_and_methods.dart';
import '../models/audio_file.dart';
import '../widgets/audio_list_item.dart';
import 'package:path/path.dart' as path;
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';

class LibraryScreen extends StatefulWidget {
  final List<AudioFile> initialAudioFiles;
  LibraryScreen({Key? key, this.initialAudioFiles = const []}) : super(key: key);

  @override
  _LibraryScreenState createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  List<AudioFile> audioFiles = [];
  bool _sortAscending = false;
  late final VoidCallback _recordingListener;

  @override
  void initState() {
    super.initState();
    audioFiles = widget.initialAudioFiles.where((f) => f.id.endsWith('.opus') || f.id.endsWith('.mp3')).toList();
    if (audioFiles.isEmpty) {
      _loadAudioFiles();
    }
    _recordingListener = () {
      if (mounted) _loadAudioFiles();
    };
    recordingCompletedNotifier.addListener(_recordingListener);
  }

  @override
  void dispose() {
    recordingCompletedNotifier.removeListener(_recordingListener);
    super.dispose();
  }

  Future<void> _loadAudioFiles() async {
    final dirPath = await FileManager.getDocumentPath();
    final directory = Directory(dirPath);
    final List<FileSystemEntity> files = directory.listSync().where((f) => f.path.endsWith('.opus') || f.path.endsWith('.mp3')).toList();

    Future<String> _getDuration(String filePath) async {
      try {
        final player = AudioPlayer();
        final duration = await player.setFilePath(filePath);
        await player.dispose();
        if (duration == null) return '00:00';
        final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
        final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
        return '$minutes:$seconds';
      } catch (e) {
        return '00:00';
      }
    }

    final fileList = files.whereType<File>().toList();
    final durations = await Future.wait(fileList.map((file) => _getDuration(file.path)));

    final loadedAudioFiles = <AudioFile>[];
    for (int i = 0; i < fileList.length; i++) {
      final file = fileList[i];
      final stat = file.statSync();
      final title = path.basenameWithoutExtension(file.path);
      final date = _formatDate(stat.modified);
      final duration = durations[i];
      loadedAudioFiles.add(AudioFile(
        id: file.path,
        title: title,
        date: date,
        duration: duration,
      ));
    }

    // Sort by date
    loadedAudioFiles.sort((a, b) {
      final aFile = File(a.id);
      final bFile = File(b.id);
      final aDate = aFile.statSync().modified;
      final bDate = bFile.statSync().modified;
      return _sortAscending ? aDate.compareTo(bDate) : bDate.compareTo(aDate);
    });

    setState(() {
      audioFiles = loadedAudioFiles;
    });
  }

  String _formatDate(DateTime dateTime) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final fileDate = DateTime(dateTime.year, dateTime.month, dateTime.day);
    final timeFormat = DateFormat.jm();

    final formattedTime = timeFormat.format(dateTime);
    final diff = today.difference(fileDate).inDays;

    if (diff == 0) return 'Today at $formattedTime';
    if (diff == 1) return 'Yesterday at $formattedTime';
    return DateFormat("MMMM d 'at' h:mm a").format(dateTime);
  }

  Future<void> _deleteAllFiles() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete All Audio Files'),
        content: Text('Are you sure you want to delete all audio files? This action cannot be undone.'),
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
    if (confirmed == true) {
      for (final file in audioFiles) {
        try {
          await FileManager.deleteConvertedFile(file.id);
        } catch (_) {}
      }
      setState(() {
        audioFiles.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('All files deleted successfully')),
      );
    }
  }

  void _toggleSortOrder() {
    setState(() {
      _sortAscending = !_sortAscending;
      audioFiles.sort((a, b) {
        final aFile = File(a.id);
        final bFile = File(b.id);
        final aDate = aFile.statSync().modified;
        final bDate = bFile.statSync().modified;
        return _sortAscending ? aDate.compareTo(bDate) : bDate.compareTo(aDate);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Sound2Social'),
        actions: [
          IconButton(
            icon: Icon(Icons.delete),
            tooltip: 'Delete All',
            onPressed: audioFiles.isEmpty ? null : _deleteAllFiles,
          ),
          IconButton(
            icon: Icon(_sortAscending ? Icons.arrow_upward : Icons.arrow_downward),
            tooltip: 'Sort by Date',
            onPressed: () => _toggleSortOrder(),
          ),
        ],
      ),
      body: audioFiles.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.library_music, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 24),
                  Text(
                    'No files recorded yet.',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.grey[700]),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Record files to share them.',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.grey[500]),
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadAudioFiles,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: ListView.builder(
                  itemCount: audioFiles.length,
                  itemBuilder: (context, index) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10.0),
                      child: AudioListItem(
                        audioFile: audioFiles[index],
                        onDelete: () {
                          setState(() {
                            audioFiles.removeAt(index);
                          });
                        },
                        onRename: (newPath, newTitle) {
                          setState(() {
                            audioFiles[index] = AudioFile(
                              id: newPath,
                              title: newTitle,
                              duration: audioFiles[index].duration,
                              date: audioFiles[index].date,
                            );
                          });
                        },
                      ),
                    );
                  },
                ),
              ),
            ),
    );
  }
}
