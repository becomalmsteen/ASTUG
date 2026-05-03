import 'package:postgrest/postgrest.dart';

/// Mensagem legível para SnackBars, incluindo código PostgreSQL/PostgREST quando existir.
String formatGerenteError(Object error) {
  if (error is PostgrestException) {
    final msg = error.message.trim();
    final code = error.code?.trim();
    final hint = error.hint?.trim();
    final details = error.details?.toString().trim();
    final parts = <String>[
      if (msg.isNotEmpty) msg,
      if (code != null && code.isNotEmpty) 'Código: $code',
      if (details != null && details.isNotEmpty) 'Detalhes: $details',
      if (hint != null && hint.isNotEmpty) 'Sugestão: $hint',
    ];
    return parts.join('\n');
  }
  return error.toString();
}
