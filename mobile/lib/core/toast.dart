import 'package:material_ui/material_ui.dart';

enum ToastType { success, error, info }

void showToast(
  ScaffoldMessengerState messenger,
  String message, {
  ToastType type = ToastType.info,
}) {
  final (color, icon) = switch (type) {
    ToastType.success => (const Color(0xFF16A34A), Icons.check_circle_outline),
    ToastType.error => (const Color(0xFFDC2626), Icons.error_outline),
    ToastType.info => (const Color(0xFF0284C7), Icons.info_outline),
  };

  messenger // cascade operateur 
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: color,
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 3),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        content: Row(
          children: [
            Icon(icon, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
}