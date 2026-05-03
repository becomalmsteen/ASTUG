import 'package:isar/isar.dart';

part 'cached_notification.g.dart';

@collection
class CachedNotification {
  Id id = Isar.autoIncrement;

  /// Chave estável para upsert: userId + remoteId ou fallback por conteúdo.
  @Index(unique: true, replace: true)
  late String cacheKey;

  late String userId;

  /// id da linha no Supabase, se existir.
  String remoteId = '';

  late String title;
  late String body;

  DateTime? createdAt;
  DateTime? readAt;
  late DateTime fetchedAt;
}
