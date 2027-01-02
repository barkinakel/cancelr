import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

// Owner: Zeynep
// Keeps an unsaved Add form on the phone with Shared Preferences,
// so the user doesn't lose what they typed if they leave the app.
// Each user has their own draft, so the next user on the same phone can't see it.
class DraftService {
  DraftService([this.userId]);

  // The signed-in user's id. Each user's draft is saved under its own key.
  final String? userId;

  // The old key from before drafts were kept per user.
  static const _oldKey = 'add_form_draft';

  String get _key => userId == null ? _oldKey : '${_oldKey}_$userId';

  // Saves the draft as a JSON text.
  Future<void> save(Map<String, dynamic> draft) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(draft));
  }

  // Returns the saved draft, or null if there is none.
  Future<Map<String, dynamic>?> load() async {
    final prefs = await SharedPreferences.getInstance();
    // A draft saved with the old key could belong to anyone, so it is removed.
    if (userId != null) await prefs.remove(_oldKey);
    final text = prefs.getString(_key);
    if (text == null) return null;
    try {
      return jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      // A broken draft is ignored instead of crashing the app.
      return null;
    }
  }

  // Deletes the draft, for example after the card is saved.
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}