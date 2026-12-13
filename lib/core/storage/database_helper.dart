import 'dart:convert';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../../models/download_task.dart';
import '../../models/media_format.dart';
import '../../models/platform_type.dart';

class DatabaseHelper {
  static const _databaseName = 'universal_downloader.db';
  static const _databaseVersion = 2;
  static const tableTasks = 'download_tasks';
  static const tableSettings = 'app_settings';

  static Database? _database;

  Future<Database> get database async {
    _database ??= await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _databaseName);

    return await openDatabase(
      path,
      version: _databaseVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $tableTasks (
            id TEXT PRIMARY KEY,
            url TEXT NOT NULL,
            title TEXT NOT NULL,
            platform TEXT NOT NULL,
            thumbnail_url TEXT,
            format_json TEXT NOT NULL,
            file_path TEXT NOT NULL,
            temp_path TEXT NOT NULL,
            status TEXT NOT NULL,
            progress REAL NOT NULL,
            downloaded_bytes INTEGER NOT NULL,
            total_bytes INTEGER NOT NULL,
            error_message TEXT,
            created_at TEXT NOT NULL,
            completed_at TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE $tableSettings (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS $tableSettings (
              key TEXT PRIMARY KEY,
              value TEXT NOT NULL
            )
          ''');
        }
      },
    );
  }

  Future<Map<String, String>> getAllSettings() async {
    final db = await database;
    final rows = await db.query(tableSettings);
    return {
      for (final row in rows)
        row['key'] as String: row['value'] as String,
    };
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert(
      tableSettings,
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> insertTask(DownloadTask task) async {
    final db = await database;
    await db.insert(
      tableTasks,
      {
        'id': task.id,
        'url': task.url,
        'title': task.title,
        'platform': task.platform.name,
        'thumbnail_url': task.thumbnailUrl,
        'format_json': jsonEncode(task.format.toJson()),
        'file_path': task.filePath,
        'temp_path': task.tempPath,
        'status': task.status.name,
        'progress': task.progress,
        'downloaded_bytes': task.downloadedBytes,
        'total_bytes': task.totalBytes,
        'error_message': task.errorMessage,
        'created_at': task.createdAt.toIso8601String(),
        'completed_at': task.completedAt?.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateTaskStatus(
    String id,
    DownloadStatus status, {
    String? errorMessage,
    String? filePath,
    DateTime? completedAt,
  }) async {
    final db = await database;
    final Map<String, dynamic> values = {
      'status': status.name,
      'error_message': errorMessage,
    };
    if (filePath != null) values['file_path'] = filePath;
    if (completedAt != null) values['completed_at'] = completedAt.toIso8601String();

    await db.update(
      tableTasks,
      values,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> updateTaskProgress({
    required String id,
    required double progress,
    required int downloadedBytes,
    required int totalBytes,
  }) async {
    final db = await database;
    await db.update(
      tableTasks,
      {
        'progress': progress,
        'downloaded_bytes': downloadedBytes,
        'total_bytes': totalBytes,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteTask(String id) async {
    final db = await database;
    await db.delete(
      tableTasks,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<DownloadTask>> getAllTasks() async {
    final db = await database;
    final maps = await db.query(tableTasks, orderBy: 'created_at DESC');

    return maps.map((map) {
      final formatJson = jsonDecode(map['format_json'] as String) as Map<String, dynamic>;
      final format = MediaFormat.fromJson(formatJson);

      var status = DownloadStatus.values.byName(map['status'] as String);
      // If task was downloading/processing when app was killed, mark as paused/queued
      if (status == DownloadStatus.downloading || status == DownloadStatus.processing) {
        status = DownloadStatus.paused;
      }

      final platformName = map['platform'] as String;
      final platform = PlatformType.values.firstWhere(
        (p) => p.name == platformName,
        orElse: () => PlatformType.direct,
      );

      return DownloadTask(
        id: map['id'] as String,
        url: map['url'] as String,
        title: map['title'] as String,
        platform: platform,
        thumbnailUrl: map['thumbnail_url'] as String?,
        format: format,
        filePath: map['file_path'] as String,
        tempPath: map['temp_path'] as String,
        status: status,
        progress: (map['progress'] as num).toDouble(),
        downloadedBytes: map['downloaded_bytes'] as int,
        totalBytes: map['total_bytes'] as int,
        errorMessage: map['error_message'] as String?,
        createdAt: DateTime.parse(map['created_at'] as String),
        completedAt: map['completed_at'] != null
            ? DateTime.parse(map['completed_at'] as String)
            : null,
      );
    }).toList();
  }
}
