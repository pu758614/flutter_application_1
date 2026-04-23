import 'dart:js_interop';
import 'dart:math';
import 'package:web/web.dart' as web;

const _stateKey = 'line_oauth_state';
const _lineRedirectUri = 'https://bibl-d1b5d.web.app';

/// 檢查目前 URL 是否為 LINE OAuth callback，若是則回傳 code
String? getLineCallbackCode() {
  final uri = Uri.parse(web.window.location.href);
  final code = uri.queryParameters['code'];
  final state = uri.queryParameters['state'];
  // 使用 localStorage（跨分頁共享），解決手機 LINE app redirect 開新分頁的問題
  final savedState = web.window.localStorage.getItem(_stateKey);

  if (code != null &&
      state != null &&
      savedState != null &&
      state == savedState) {
    return code;
  }
  return null;
}

/// 跳轉至 LINE OAuth 授權頁
void redirectToLineAuth(String channelId) {
  final state = Random().nextInt(999999999).toString();
  web.window.localStorage.setItem(_stateKey, state);

  final url = Uri(
    scheme: 'https',
    host: 'access.line.me',
    path: '/oauth2/v2.1/authorize',
    queryParameters: {
      'response_type': 'code',
      'client_id': channelId,
      'redirect_uri': _lineRedirectUri,
      'state': state,
      'scope': 'profile',
    },
  ).toString();

  web.window.location.assign(url);
}

/// 登入完成後清除 URL 的 code 參數
void cleanLineCallbackUrl() {
  web.window.history.replaceState(''.toJS, '', '/');
  web.window.localStorage.removeItem(_stateKey);
}

const _linkModeKey = 'line_link_mode';

/// 標記本次 LINE OAuth 是綁定模式
void setLineLinkMode() {
  web.window.localStorage.setItem(_linkModeKey, '1');
}

/// 檢查是否為綁定模式
bool isLineLinkMode() {
  return web.window.localStorage.getItem(_linkModeKey) == '1';
}

/// 清除綁定模式標記
void clearLineLinkMode() {
  web.window.localStorage.removeItem(_linkModeKey);
}
