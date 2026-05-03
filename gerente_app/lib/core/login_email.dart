/// Igual à convenção em astug_core (gerente não depende de astug_core).
String syntheticLoginEmailFromName(String displayName) {
  const domain = 'astug.demo';
  final slug = displayName
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), '.')
      .replaceAll(RegExp(r'[^a-z0-9.]'), '');
  final user = slug.isEmpty ? 'usuario' : slug;
  return '$user@$domain';
}
