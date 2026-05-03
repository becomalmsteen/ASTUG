/// Domínio do e-mail derivado do nome; o utilizador tem de existir no Supabase
/// Auth com este e-mail exacto (ex.: `wenderson.santos@astug.demo`).
const kAstugSyntheticLoginDomain = 'astug.demo';

String _foldPtDiacritics(String input) {
  // Normalização simples (PT-BR/PT-PT) para manter estabilidade do e-mail.
  // Evita que "João" vire "jo" (perdendo a vogal) e quebre logins existentes.
  return input
      .replaceAll(RegExp(r'[áàâãä]', caseSensitive: false), 'a')
      .replaceAll(RegExp(r'[éèêë]', caseSensitive: false), 'e')
      .replaceAll(RegExp(r'[íìîï]', caseSensitive: false), 'i')
      .replaceAll(RegExp(r'[óòôõö]', caseSensitive: false), 'o')
      .replaceAll(RegExp(r'[úùûü]', caseSensitive: false), 'u')
      .replaceAll(RegExp(r'[ç]', caseSensitive: false), 'c')
      .replaceAll(RegExp(r'[ñ]', caseSensitive: false), 'n');
}

/// Converte o nome visível num e-mail sintético para `signInWithPassword`.
String syntheticLoginEmailFromName(String displayName) {
  final slug = _foldPtDiacritics(displayName)
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), '.')
      .replaceAll(RegExp(r'[^a-z0-9.]'), '');
  final user = slug.isEmpty ? 'usuario' : slug;
  return '$user@$kAstugSyntheticLoginDomain';
}
