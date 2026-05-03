import 'package:supabase_flutter/supabase_flutter.dart';

/// Cliente Supabase após [Supabase.initialize] em [main].
SupabaseClient get supabaseClient => Supabase.instance.client;
