/// Quem pode aparecer no seletor de motorista.
/// Por defeito só `driver` e `both`; opcionalmente contas `student`.
List<Map<String, dynamic>> peopleForDriverPicker(
  List<Map<String, dynamic>> allPeople, {
  required bool includeStudentAccounts,
  Set<String> takenUserIds = const {},
}) {
  return allPeople.where((p) {
    final id = p['id'] as String?;
    if (id == null) return false;
    if (takenUserIds.contains(id)) return false;
    if ((p['role'] as String?) == 'manager') return false;
    if (includeStudentAccounts) return true;
    final r = p['role'] as String?;
    return r == 'driver' || r == 'both';
  }).toList();
}

/// Texto para dropdowns de escolha de pessoa (motorista, etc.).
String personOptionLabel(Map<String, dynamic> p) {
  final email = (p['email'] as String?)?.trim() ?? '';
  final name = (p['full_name'] as String?)?.trim() ?? '';
  final role = (p['role'] as String?)?.trim() ?? '?';
  final id = p['id'] as String?;

  final head = <String>[];
  if (name.isNotEmpty) head.add(name);
  if (email.isNotEmpty) head.add(email);
  if (head.isEmpty && id != null && id.length >= 8) {
    head.add('id ${id.substring(0, 8)}…');
  }
  if (head.isEmpty) head.add('sem nome/email');

  return '${head.join(' · ')} · $role';
}
