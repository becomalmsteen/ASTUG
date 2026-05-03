import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';

import 'schemas/cached_notification.dart';
import 'schemas/local_photo.dart';

Isar? _isar;

/// Abre (ou reutiliza) a base Isar da aplicação.
Future<Isar> openAstugLocal() async {
  if (_isar != null && _isar!.isOpen) return _isar!;
  final dir = await getApplicationDocumentsDirectory();
  _isar = await Isar.open(
    [CachedNotificationSchema, LocalPhotoSchema],
    directory: dir.path,
    name: 'astug_local',
  );
  return _isar!;
}

Isar? get astugLocalOrNull => _isar;

Future<void> closeAstugLocal() async {
  await _isar?.close();
  _isar = null;
}
