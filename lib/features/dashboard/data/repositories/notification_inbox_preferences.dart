import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../auth/domain/models/user_profile.dart';
import '../../domain/models/student_learning_data.dart';

class NotificationInboxSettings {
  const NotificationInboxSettings({
    this.courseActivity = true,
    this.learningProgress = true,
  });

  final bool courseActivity;
  final bool learningProgress;

  bool allows(StudentLearningActivity activity) =>
      activity.activityType == 'course_progress'
      ? learningProgress
      : courseActivity;

  Map<String, dynamic> toJson() => {
    'courseActivity': courseActivity,
    'learningProgress': learningProgress,
  };
}

class NotificationInboxReadState {
  NotificationInboxReadState({
    Set<String> readIds = const <String>{},
    Set<String> hiddenIds = const <String>{},
  }) : readIds = Set.unmodifiable(readIds),
       hiddenIds = Set.unmodifiable(hiddenIds);

  final Set<String> readIds;
  final Set<String> hiddenIds;
}

/// Device preferences only. Course activity and progress remain on the server.
class NotificationInboxPreferences {
  NotificationInboxPreferences(UserProfile profile)
    : scope = _scopeFor(profile);

  final String scope;
  static int _revision = 0;
  static final _changes = ValueNotifier<({String scope, int revision})?>(null);

  static ValueListenable<({String scope, int revision})?> get changes =>
      _changes;

  String get _prefix =>
      'sipapin.notificationInbox.${Uri.encodeComponent(scope)}';

  static String _scopeFor(UserProfile profile) {
    final id = profile.id?.trim() ?? '';
    if (id.isNotEmpty) return 'id:$id';
    final nim = profile.nim.trim();
    if (nim.isNotEmpty) return 'nim:$nim';
    throw StateError('Identitas akun belum tersedia. Silakan masuk kembali.');
  }

  Future<NotificationInboxSettings> loadSettings() async {
    final preferences = await SharedPreferences.getInstance();
    final stored = preferences.getString('$_prefix.settings');
    if (stored == null) return const NotificationInboxSettings();
    final json = jsonDecode(stored);
    if (json is! Map) {
      throw const FormatException('Pengaturan notifikasi tidak dapat dibaca.');
    }
    return NotificationInboxSettings(
      courseActivity: json['courseActivity'] is bool
          ? json['courseActivity'] as bool
          : true,
      learningProgress: json['learningProgress'] is bool
          ? json['learningProgress'] as bool
          : true,
    );
  }

  Future<void> saveSettings(NotificationInboxSettings settings) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      '$_prefix.settings',
      jsonEncode(settings.toJson()),
    );
    if (!saved) throw StateError('Pengaturan belum berhasil disimpan.');
    _changes.value = (scope: scope, revision: ++_revision);
  }

  Future<NotificationInboxReadState> loadReadState() async {
    final preferences = await SharedPreferences.getInstance();
    final stored = preferences.getString('$_prefix.state');
    if (stored == null) return NotificationInboxReadState();
    final json = jsonDecode(stored);
    if (json is! Map) {
      throw const FormatException('Status baca notifikasi tidak dapat dibaca.');
    }
    Set<String> readIds(String key) {
      final values = json[key];
      if (values is! List) return <String>{};
      return values.whereType<String>().toSet();
    }

    return NotificationInboxReadState(
      readIds: readIds('read'),
      hiddenIds: readIds('hidden'),
    );
  }

  Future<void> saveReadState(NotificationInboxReadState state) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      '$_prefix.state',
      jsonEncode({
        'read': state.readIds.toList()..sort(),
        'hidden': state.hiddenIds.toList()..sort(),
      }),
    );
    if (!saved) throw StateError('Status notifikasi belum berhasil disimpan.');
    _changes.value = (scope: scope, revision: ++_revision);
  }
}

/// Server IDs are preferred; the fallback identifies an existing activity only.
String notificationActivityId(StudentLearningActivity activity) {
  if (activity.id.trim().isNotEmpty) return activity.id;
  return jsonEncode([
    activity.activityType,
    activity.createdAt?.toUtc().toIso8601String(),
    activity.title,
    activity.courseTitle,
  ]);
}
