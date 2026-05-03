import 'package:isar/isar.dart';

import 'schemas/cached_notification.dart';

/// Carrega notificações em cache para o utilizador, mais recentes primeiro.
Future<List<CachedNotification>> loadCachedNotifications(
  Isar isar,
  String userId,
) async {
  final rows =
      await isar.cachedNotifications.filter().userIdEqualTo(userId).findAll();
  int ts(CachedNotification c) =>
      (c.createdAt ?? c.fetchedAt).millisecondsSinceEpoch;
  rows.sort((a, b) => ts(b).compareTo(ts(a)));
  return rows;
}

/// Persiste linhas vindas do Supabase (upsert por [CachedNotification.cacheKey]).
Future<void> mergeNotificationsFromRemote(
  Isar isar,
  String userId,
  List<Map<String, dynamic>> remoteRows,
) async {
  final now = DateTime.now();
  await isar.writeTxn(() async {
    for (final m in remoteRows) {
      final remoteId = m['id']?.toString() ?? '';
      DateTime? created;
      final ca = m['created_at'];
      if (ca != null) {
        created = DateTime.tryParse(ca.toString());
      }
      DateTime? readAt;
      final ra = m['read_at'];
      if (ra != null) {
        readAt = DateTime.tryParse(ra.toString());
      }
      final title = m['title'] as String? ?? '';
      final body = m['body'] as String? ?? '';
      final cacheKey = remoteId.isNotEmpty
          ? '$userId|$remoteId'
          : '$userId|h${title.hashCode}|${created?.millisecondsSinceEpoch ?? 0}';

      final c = CachedNotification()
        ..cacheKey = cacheKey
        ..userId = userId
        ..remoteId = remoteId
        ..title = title
        ..body = body
        ..createdAt = created
        ..readAt = readAt
        ..fetchedAt = now;
      await isar.cachedNotifications.put(c);
    }
  });
}

/// Converte modelo local para o formato usado pela UI de lista.
Map<String, dynamic> cachedNotificationToUiRow(CachedNotification c) => {
      'title': c.title,
      'body': c.body,
      'created_at': c.createdAt?.toIso8601String(),
      'read_at': c.readAt?.toIso8601String(),
      'id': c.remoteId.isEmpty ? null : c.remoteId,
    };
