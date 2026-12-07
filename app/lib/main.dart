import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ai/ai_api.dart';
import 'ai/ai_chat_screen.dart';
import 'ai/wengo_theme.dart';

/// Temporary entry point, only so the AI Assistant screen can be run on its
/// own:
///   flutter run -d chrome
/// Replace this file with the app's real entry point (auth, shell, bottom bar)
/// once the rest of Wengo is in place.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final String userId = await loadOrCreateUserId();
  runApp(WengoAiApp(userId: userId));
}

const String _userIdKey = 'wengo_user_id';
final RegExp _hex24 = RegExp(r'^[0-9a-f]{24}$');

/// The id this browser or device uses with the backend.
///
/// The backend trusts the x-user-id header and creates the User document the
/// first time it sees an id, so a random 24-hex id stored once per device is
/// enough until the real auth layer exists. Swap this for the signed-in user
/// id when auth is in place.
Future<String> loadOrCreateUserId() async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final String? saved = prefs.getString(_userIdKey);
  if (saved != null && _hex24.hasMatch(saved)) return saved;

  final Random random = Random.secure();
  final String id = List<String>.generate(
    24,
    (_) => random.nextInt(16).toRadixString(16),
  ).join();
  await prefs.setString(_userIdKey, id);
  return id;
}

class WengoAiApp extends StatefulWidget {
  const WengoAiApp({super.key, required this.userId});

  final String userId;

  @override
  State<WengoAiApp> createState() => _WengoAiAppState();
}

class _WengoAiAppState extends State<WengoAiApp> {
  late final AiApi _api = AiApi(
    baseUrl: defaultAiBaseUrl(),
    userId: widget.userId,
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Wengo AI Assistant',
      debugShowCheckedModeBanner: false,
      theme: wengoLightTheme(),
      home: AiChatScreen(api: _api),
    );
  }
}
