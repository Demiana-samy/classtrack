import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:classtrack/features/classes/domain/logic/join_code.dart';
import 'package:classtrack/core/theme/app_theme.dart';

/// Join code with a Copy button (design screen 5). Used on Create Class and Class Details.
class JoinCodeCard extends StatelessWidget {
  const JoinCodeCard({super.key, required this.code, this.onRefresh});

  final String code;

  /// Create Class only: pick another random code before saving.
  final VoidCallback? onRefresh;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(backgroundColor: AppColors.card, content: Text('Join code $code copied')),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          const Text('Join code', style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 4),
          // Implicit: a new code flips in when the teacher taps "New code".
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, 0.4), end: Offset.zero).animate(a),
                child: child,
              ),
            ),
            child: Text(
              code,
              key: ValueKey(code),
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w600, letterSpacing: 6),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: AppColors.success),
                onPressed: () => _copy(context),
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('Copy'),
              ),
              TextButton.icon(
                key: const Key('show-qr-button'),
                style: TextButton.styleFrom(foregroundColor: AppColors.primary),
                onPressed: () => showJoinQr(context, code),
                icon: const Icon(Icons.qr_code_2, size: 18),
                label: const Text('Show QR'),
              ),
              if (onRefresh != null)
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: AppColors.muted),
                  onPressed: onRefresh,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('New code'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Big QR code for the class: students scan it with the Join Class screen.
Future<void> showJoinQr(BuildContext context, String code) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.card,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Students scan this to join', style: TextStyle(color: AppColors.muted)),
              const SizedBox(height: 16),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.8, end: 1),
                duration: const Duration(milliseconds: 450),
                curve: Curves.easeOutBack,
                builder: (context, v, child) => Transform.scale(scale: v, child: child),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: QrImageView(
                    data: JoinCode.toQrPayload(code),
                    size: 220,
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                code,
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600, letterSpacing: 6),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
