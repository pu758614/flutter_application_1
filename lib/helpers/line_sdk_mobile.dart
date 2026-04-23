import 'package:flutter_line_sdk/flutter_line_sdk.dart';

Future<void> initLineSdk(String channelId) async {
  await LineSDK.instance.setup(channelId);
}

Future<String?> getLineMobileToken() async {
  try {
    final result = await LineSDK.instance.login(scopes: ['profile']);
    return result.accessToken.value;
  } catch (_) {
    return null;
  }
}
