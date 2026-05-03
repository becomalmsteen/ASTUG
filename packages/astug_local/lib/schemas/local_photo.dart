import 'package:isar/isar.dart';

part 'local_photo.g.dart';

@collection
class LocalPhoto {
  Id id = Isar.autoIncrement;

  late String localPath;
  late String ownerUserId;

  /// avatar | other
  late String kind;

  late DateTime createdAt;
  bool uploaded = false;
}
