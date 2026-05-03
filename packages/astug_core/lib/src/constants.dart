import 'package:flutter/material.dart';

/// Rota demo criada na migração SQL (deve coincidir com o servidor).
const String kDemoRouteId = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';

const String kTestUserEmail = 'cursofnde@gmail.com';

/// Se `true`, o router não exige sessão (só para ver a UI). **Repor `false`** quando
/// o login com Supabase estiver configurado.
const bool kSkipAuthForUiPreview = false;

/// Cor primária ASTUG usada no header e na navegação.
const Color kAstugBlue = Color(0xFF0B5FD3);
const Color kAstugBlueDark = Color(0xFF083C86);
