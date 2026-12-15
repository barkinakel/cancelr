import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

// Owner: Zeynep
// Keeps an unsaved Add form on the phone with Shared Preferences,
// so the user doesn't lose what they typed if they leave the app.
class DraftService {
  static const _key = 'add_form_draft';

  // Saves the draft as a JSON text.
  Future<void> save(Map<String, dynamic> draft) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(draft));
  }

  // Returns the saved draft, or null if there is none.
  Future<Map<String, dynamic>?> load() async {
    final prefs = await SharedPreferences.getInstance();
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