import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import '../helpers/line_web_helper_unsupported.dart'
    if (dart.library.js_interop) '../helpers/line_web_helper_web.dart';
import '../helpers/line_sdk_stub.dart'
    if (dart.library.io) '../helpers/line_sdk_mobile.dart';

const _webClientId =
    '1081702815722-s9jch9216fje249ebkf9qre5g48790er.apps.googleusercontent.com';
const _lineChannelId = '2009872782';
const _lineWebRedirectUri = 'https://bibl-d1b5d.web.app';

class AuthProvider extends ChangeNotifier {
  User? _user;
  bool _isLoading = false;
  bool _isHandlingCallback = false;
  String? _error;
  String? _linkedLineDisplayName;

  User? get user => _user;
  bool get isSignedIn => _user != null;
  bool get isLoading => _isLoading;
  bool get isHandlingCallback => _isHandlingCallback;
  String? get error => _error;
  String? get uid => _user?.uid;

  bool get isLineUser => _user?.uid.startsWith('line:') ?? false;
  String? get linkedLineDisplayName => _linkedLineDisplayName;
  bool get hasLinkedLine => _linkedLineDisplayName != null;

  String get displayName {
    if (_user == null) return '未登入';
    return _user!.displayName ?? _user!.email ?? '已登入';
  }

  AuthProvider() {
    _user = FirebaseAuth.instance.currentUser;
    FirebaseAuth.instance.authStateChanges().listen((user) {
      _user = user;
      if (user != null && !isLineUser) {
        _loadLineLink();
      } else {
        _linkedLineDisplayName = null;
      }
      notifyListeners();
    });
    // 網頁版：檢查是否為 LINE OAuth callback
    if (kIsWeb) {
      _checkWebLineCallback();
    }
    // 初始化時讀取 LINE 綁定狀態
    if (_user != null && !isLineUser) {
      _loadLineLink();
    }
  }

  Future<void> _loadLineLink() async {
    if (_user == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_user!.uid)
          .get(const GetOptions(source: Source.server));
      debugPrint('_loadLineLink: uid=${_user!.uid}, exists=${doc.exists}, data=${doc.data()}');
      if (doc.exists && doc.data()?['lineDisplayName'] != null) {
        _linkedLineDisplayName = doc.data()!['lineDisplayName'] as String;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('_loadLineLink error: $e');
      // 伺服器讀取失敗時 fallback 到快取
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(_user!.uid)
            .get(const GetOptions(source: Source.cache));
        if (doc.exists && doc.data()?['lineDisplayName'] != null) {
          _linkedLineDisplayName = doc.data()!['lineDisplayName'] as String;
          notifyListeners();
        }
      } catch (_) {}
    }
  }

  Future<void> _checkWebLineCallback() async {
    final code = getLineCallbackCode();
    debugPrint('_checkWebLineCallback: code=${code != null ? '${code.substring(0, 6)}...' : 'null'}');
    if (code == null) return;

    _isHandlingCallback = true;
    notifyListeners();

    final linkMode = isLineLinkMode();
    debugPrint('_checkWebLineCallback: linkMode=$linkMode');

    if (linkMode) {
      // 綁定模式：等 Firebase Auth 恢復 session
      clearLineLinkMode();
      final user = await FirebaseAuth.instance.authStateChanges().first;
      debugPrint('_checkWebLineCallback: user=${user?.uid}, _user=${_user?.uid}');
      if (user != null) {
        _user = user; // 確保 _user 已設定
        await _linkLineWithCode(code);
      } else {
        _error = '登入狀態已失效，請重新登入後再綁定';
        debugPrint('_checkWebLineCallback: user is null, binding skipped');
      }
    } else {
      // 登入模式
      await _exchangeLineCodeForToken(code);
    }

    _isHandlingCallback = false;
    notifyListeners();
  }

  // ── Google 登入 ───────────────────────────────────────────
  Future<void> signInWithGoogle() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final googleUser = await GoogleSignIn(
        clientId: kIsWeb ? _webClientId : null,
      ).signIn();
      if (googleUser == null) {
        _error = '登入被取消';
        _isLoading = false;
        notifyListeners();
        return;
      }
      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      await FirebaseAuth.instance.signInWithCredential(credential);
    } on FirebaseAuthException catch (e) {
      _error = '${e.code}: ${e.message}';
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ── LINE 登入 ─────────────────────────────────────────────
  Future<void> signInWithLine() async {
    if (kIsWeb) {
      redirectToLineAuth(_lineChannelId);
      return;
    }
    await _signInWithLineMobile();
  }

  Future<void> _signInWithLineMobile() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await initLineSdk(_lineChannelId);
      final accessToken = await getLineMobileToken();
      if (accessToken == null) {
        _error = '登入被取消';
        return;
      }
      final response = await http.post(
        Uri.parse('https://bibl-d1b5d.web.app/api/lineExchangeCode'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'accessToken': accessToken}),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final customToken = body['customToken'] as String;
        await FirebaseAuth.instance.signInWithCustomToken(customToken);
      } else {
        _error = 'LINE 登入失敗 (${response.statusCode})';
        debugPrint('lineLogin error: ${response.body}');
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _exchangeLineCodeForToken(String code) async {
    try {
      cleanLineCallbackUrl();
      final response = await http.post(
        Uri.parse('https://bibl-d1b5d.web.app/api/lineExchangeCode'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'code': code,
          'redirectUri': _lineWebRedirectUri,
        }),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final customToken = body['customToken'] as String;
        await FirebaseAuth.instance.signInWithCustomToken(customToken);
      } else {
        _error = 'LINE 登入失敗 (${response.statusCode})';
        debugPrint('lineExchangeCodeWeb error: ${response.body}');
      }
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  // ── 綁定 LINE ─────────────────────────────────────────────
  Future<bool> linkLine() async {
    if (kIsWeb) {
      // 標記為綁定模式，跳轉至 LINE OAuth
      setLineLinkMode();
      redirectToLineAuth(_lineChannelId);
      return false; // 頁面已跳走
    }
    return await _linkLineMobile();
  }

  Future<bool> _linkLineMobile() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await initLineSdk(_lineChannelId);
      final accessToken = await getLineMobileToken();
      if (accessToken == null) {
        _error = '取消綁定';
        return false;
      }
      final idToken = await _user!.getIdToken();
      final response = await http.post(
        Uri.parse('https://bibl-d1b5d.web.app/api/linkLine'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode({'accessToken': accessToken}),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        _linkedLineDisplayName = body['lineDisplayName'] as String;
        notifyListeners();
        return true;
      } else {
        _error = '綁定失敗 (${response.statusCode})';
        debugPrint('linkLine error: ${response.body}');
        return false;
      }
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _linkLineWithCode(String code) async {
    debugPrint('_linkLineWithCode: starting, _user=${_user?.uid}');
    try {
      cleanLineCallbackUrl();
      final idToken = await _user!.getIdToken();
      debugPrint('_linkLineWithCode: got idToken, posting to /api/linkLine');
      final response = await http.post(
        Uri.parse('https://bibl-d1b5d.web.app/api/linkLine'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode({
          'code': code,
          'redirectUri': _lineWebRedirectUri,
        }),
      );
      debugPrint('_linkLineWithCode: response status=${response.statusCode}');
      debugPrint('_linkLineWithCode: response body=${response.body}');
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        _linkedLineDisplayName = body['lineDisplayName'] as String;
        debugPrint('_linkLineWithCode: success, name=$_linkedLineDisplayName');
      } else {
        _error = '綁定失敗 (${response.statusCode})';
        debugPrint('linkLineWeb error: ${response.body}');
      }
    } catch (e) {
      _error = '綁定失敗：$e';
      debugPrint('linkLineWithCode error: $e');
    }
    notifyListeners();
  }

  Future<void> signOut() async {
    _linkedLineDisplayName = null;
    await GoogleSignIn().signOut();
    await FirebaseAuth.instance.signOut();
  }
}
