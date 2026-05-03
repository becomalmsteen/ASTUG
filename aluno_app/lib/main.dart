import 'package:astug_core/astug_core.dart';
import 'package:astug_local/astug_local.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';

String _envOrDefine(String key) {
  final fromEnv = dotenv.env[key];
  if (fromEnv != null && fromEnv.isNotEmpty) return fromEnv;
  return String.fromEnvironment(key, defaultValue: '');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    /* CI: usar só --dart-define */
  }
  final web = dotenv.env['GOOGLE_WEB_CLIENT_ID']?.trim();
  await GoogleSignIn.instance.initialize(
    serverClientId: (web == null || web.isEmpty) ? null : web,
  );
  await bootstrapFmtc();

  final url = _envOrDefine('SUPABASE_URL');
  final key = _envOrDefine('SUPABASE_ANON_KEY');
  if (url.isEmpty || key.isEmpty || url.contains('placeholder')) {
    debugPrint('Defina SUPABASE_URL e SUPABASE_ANON_KEY em aluno_app/.env');
  }
  await Supabase.initialize(
    url: url.isNotEmpty ? url : 'https://placeholder.supabase.co',
    anonKey: key.isNotEmpty ? key : 'placeholder',
  );

  try {
    await openAstugLocal();
  } catch (e, st) {
    debugPrint('astug_local (Isar): $e\n$st');
  }

  runApp(const ProviderScope(child: AlunoApp()));
}
