import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';

String _envOrDefine(String key) {
  final fromEnv = dotenv.env[key];
  if (fromEnv != null && fromEnv.isNotEmpty) return fromEnv;
  return String.fromEnvironment(key, defaultValue: '');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {}
  final web = dotenv.env['GOOGLE_WEB_CLIENT_ID']?.trim();
  await GoogleSignIn.instance.initialize(
    serverClientId: (web == null || web.isEmpty) ? null : web,
  );

  final url = _envOrDefine('SUPABASE_URL');
  final key = _envOrDefine('SUPABASE_ANON_KEY');
  if (url.isEmpty || key.isEmpty || url.contains('placeholder')) {
    debugPrint('Defina SUPABASE_URL e SUPABASE_ANON_KEY em gerente_app/.env');
  }
  await Supabase.initialize(
    url: url.isNotEmpty ? url : 'https://placeholder.supabase.co',
    anonKey: key.isNotEmpty ? key : 'placeholder',
  );

  runApp(const ProviderScope(child: GerenteApp()));
}
