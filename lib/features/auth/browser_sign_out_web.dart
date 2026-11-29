import 'package:web/web.dart' as web;

bool wasSignedOut(String key) {
  try {
    return web.window.localStorage.getItem(key) == '1';
  } catch (_) {
    return false;
  }
}

void setSignedOut(String key, bool value) {
  try {
    final storage = web.window.localStorage;
    if (value) {
      storage.setItem(key, '1');
    } else {
      storage.removeItem(key);
    }
  } catch (_) {
    // Browser settings can block local storage independently of cookies.
  }
}
