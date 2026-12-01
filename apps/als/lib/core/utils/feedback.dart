import 'package:material_ui/material_ui.dart';

import '../network/api_exception.dart';

/// 统一轻提示。
void showAppMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// 统一错误提示：网络异常给友好文案，业务错误直接展示后端 message。
void showAppError(BuildContext context, Object error) {
  final message = switch (error) {
    ApiException e => e.message,
    _ => '出了点问题，请稍后再试',
  };
  showAppMessage(context, message);
}
