import 'package:flutter/material.dart';

import 'ai/ai_api.dart';
import 'ai/ai_chat_screen.dart';
import 'ai/wengo_theme.dart';

/// Temporary entry point, only so the AI Assistant screen can be run on its
/// own:
///   flutter run -d chrome
/// Replace this file with the app's real entry point (auth, shell, bottom bar)
/// once the rest of Wengo is in place.
void main() {
  runApp(const WengoAiApp());
}

class WengoAiApp extends StatefulWidget {
  const WengoAiApp({super.key});

  @override
  State<WengoAiApp> createState() => _WengoAiAppState();
}

class _WengoAiAppState extends State<WengoAiApp> {
  /// The backend trusts the x-user-id header. This id is the test User
  /// document created earlier; swap in the signed-in user id when auth exists.
  static const String _userId = '010000000000000000000001';

  late final AiApi _api = AiApi(baseUrl: defaultAiBaseUrl(), userId: _userId);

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
