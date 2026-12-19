import 'package:flutter/material.dart';
import 'package:classtrack/core/animations/pulse.dart';
import 'package:classtrack/core/animations/shake.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/core/di/injection.dart';
import 'package:classtrack/core/router/app_routes.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/core/widgets/countdown_ring.dart';
import 'package:classtrack/core/widgets/error_view.dart';
import 'package:classtrack/core/widgets/primary_button.dart';
import 'package:classtrack/core/widgets/status_chip.dart';
import 'package:classtrack/features/quiz/presentation/screens/quiz_screen.dart';
import 'package:classtrack/features/attendance/presentation/viewmodels/active_session_view_model.dart';
import 'package:classtrack/features/attendance/presentation/screens/result_screen.dart';

/// #13 Active Session — owner: Leader
///
/// Every enrolled student can open this, wherever they are (assignment section 4).
/// Only the server decides if the punch-in / quiz is accepted.
class ActiveSessionScreen extends StatelessWidget {
  const ActiveSessionScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<ActiveSessionViewModel>()..init(sessionId),
      child: const _ActiveSessionView(),
    );
  }
}

class _ActiveSessionView extends StatelessWidget {
  const _ActiveSessionView();

  static const _resultDelay = Duration(milliseconds: 900);

  void _goHome(BuildContext context) =>
      Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.studentHome, (route) => false);

  Future<void> _openQuiz(BuildContext context, ActiveSessionState state) async {
    final cubit = context.read<ActiveSessionViewModel>();
    final answers = await Navigator.of(context).push<List<int>>(
      MaterialPageRoute(
        builder: (quizContext) => QuizScreen(
          sessionId: state.session?.id,
          questions: state.quizQuestions,
          expiryTime: state.session?.expiryTime,
          onSubmit: (answers) => Navigator.of(quizContext).pop(answers),
        ),
      ),
    );
    if (answers != null && answers.length == AppConstants.quizQuestionCount) {
      await cubit.submitQuiz(answers);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ActiveSessionViewModel, ActiveSessionState>(
      listenWhen: (p, c) =>
          (c.result != null && p.result != c.result) || p.quizRequest != c.quizRequest,
      listener: (context, state) async {
        final r = state.result;
        if (r != null) {
          // Let the button turn green / red first (implicit animation), then open the result.
          await Future<void>.delayed(_resultDelay);
          if (!context.mounted) return;
          Navigator.of(context).pushReplacementNamed(
            AppRoutes.result,
            arguments: ResultArgs(
              accepted: r.accepted,
              reason: r.reason,
              distance: r.distance,
              radius: r.radius?.toInt(),
              scoreLater: r.accepted && (state.session?.isQuiz ?? false),
            ),
          );
          return;
        }
        _openQuiz(context, state);
      },
      builder: (context, state) {
        final cubit = context.read<ActiveSessionViewModel>();
        switch (state.status) {
          case ActiveSessionStatus.loading:
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          case ActiveSessionStatus.notFound:
            return Scaffold(
              appBar: AppBar(),
              body: ErrorView(
                title: 'Session not found',
                message: 'This attendance session does not exist anymore.',
                retryLabel: 'Back to home',
                onRetry: () => _goHome(context),
              ),
            );
          case ActiveSessionStatus.error:
            return Scaffold(
              appBar: AppBar(),
              body: ErrorView(
                message: state.message ?? 'Could not load this session.',
                retryLabel: 'Back to home',
                onRetry: () => _goHome(context),
              ),
            );
          case ActiveSessionStatus.ready:
            break;
        }

        final session = state.session!;
        final total = session.expiryTime.difference(session.startTime);
        final open = state.isOpen;

        return Scaffold(
          appBar: AppBar(title: Text(state.className ?? 'Attendance session')),
          body: SafeArea(
            // Scrolls on small phones; Spacers still center content on tall ones.
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight - 24),
                  child: IntrinsicHeight(
                    child: Column(
                      children: [
                        // Implicit animation: the banner cross-fades when the session ends.
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 400),
                          transitionBuilder: (child, a) => FadeTransition(
                            opacity: a,
                            child: ScaleTransition(scale: a, child: child),
                          ),
                          child: open
                              ? const _LiveBanner(key: ValueKey('active'))
                              : const StatusChip(
                                  key: ValueKey('ended'),
                                  label: 'Session ended',
                                  color: AppColors.muted,
                                ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          session.isQuiz ? 'Attendance quiz' : 'Location punch-in',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                        const Spacer(),
                        CountdownRing(
                          remaining: state.remaining,
                          total: total > Duration.zero
                              ? total
                              : const Duration(seconds: AppConstants.sessionDurationSeconds),
                          size: 170,
                        ),
                        const SizedBox(height: 32),
                        _ActionButton(
                          label: session.isQuiz ? 'START QUIZ' : 'PUNCH IN',
                          icon: session.isQuiz ? Icons.quiz_outlined : Icons.location_on,
                          busy: state.isSubmitting || state.isLoadingQuiz,
                          accepted: state.result?.accepted,
                          onTap: state.canAct
                              ? (session.isQuiz ? cubit.openQuiz : cubit.punchIn)
                              : null,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          !open
                              ? 'Time is up for this session.'
                              : session.isQuiz
                                  ? 'Answer all ${AppConstants.quizQuestionCount} questions before time runs out.'
                                  : 'Tap once. Your location is checked by the server.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.muted, fontSize: 13),
                        ),
                        // Implicit: the error card grows in; explicit: it shakes on every new error.
                        AnimatedSize(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                          child: state.message == null
                              ? const SizedBox(width: double.infinity)
                              : Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Shake(
                                    trigger: state.message,
                                    shakeOnMount: true,
                                    child: _MessageCard(
                                      message: state.message!,
                                      onOpenSettings: state.settingsProblem != null
                                          ? cubit.openLocationSettings
                                          : null,
                                    ),
                                  ),
                                ),
                        ),
                        const Spacer(),
                        _DistanceCard(
                          radius: session.radius,
                          distance: state.distance,
                          inside: state.looksInside,
                          locating: state.isLocating,
                          onRefresh: open ? cubit.checkLocation : null,
                        ),
                        if (!open) ...[
                          const SizedBox(height: 12),
                          PrimaryButton(label: 'Back to home', onPressed: () => _goHome(context)),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// "Session active" chip with a breathing dot.
class _LiveBanner extends StatelessWidget {
  const _LiveBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PulsingDot(color: AppColors.success, size: 8),
          SizedBox(width: 8),
          Text('Session active', style: TextStyle(color: AppColors.success, fontSize: 12)),
        ],
      ),
    );
  }
}

/// Big round PUNCH IN button (screen 13).
///
/// IMPLICIT animations: [AnimatedContainer] turns it green when the server
/// accepts and red when it rejects; [AnimatedScale] presses it in on touch;
/// [AnimatedSwitcher] swaps the icon / label / spinner.
class _ActionButton extends StatefulWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.busy,
    required this.onTap,
    this.accepted,
  });

  final String label;
  final IconData icon;
  final bool busy;
  final bool? accepted;
  final VoidCallback? onTap;

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton> {
  bool _pressed = false;

  Color get _color {
    if (widget.accepted == true) return AppColors.success;
    if (widget.accepted == false) return AppColors.danger;
    if (widget.busy) return AppColors.primaryDark;
    return widget.onTap != null ? AppColors.primary : AppColors.card;
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null && !widget.busy;
    final hasResult = widget.accepted != null;
    final fg = enabled || hasResult || widget.busy ? Colors.white : AppColors.muted;
    final label = switch (widget.accepted) {
      true => 'ACCEPTED',
      false => 'REJECTED',
      null => widget.label,
    };
    final icon = switch (widget.accepted) {
      true => Icons.check_rounded,
      false => Icons.close_rounded,
      null => widget.icon,
    };

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTap: enabled ? widget.onTap : null,
        child: AnimatedScale(
          scale: _pressed ? 0.92 : 1,
          duration: const Duration(milliseconds: 120),
          child: AnimatedContainer(
            key: const Key('punch-button'),
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic,
            width: 144,
            height: 144,
            decoration: BoxDecoration(
              color: _color,
              shape: BoxShape.circle,
              border: Border.all(
                color: enabled ? AppColors.primaryDark : AppColors.border,
                width: 6,
                strokeAlign: BorderSide.strokeAlignOutside,
              ),
              boxShadow: [
                if (enabled || hasResult)
                  BoxShadow(color: _color.withValues(alpha: 0.45), blurRadius: 28, spreadRadius: 2),
              ],
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: widget.busy
                  ? const SizedBox(
                      key: ValueKey('busy'),
                      width: 32,
                      height: 32,
                      child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
                    )
                  : Column(
                      key: ValueKey(label),
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, size: 34, color: fg),
                        const SizedBox(height: 6),
                        Text(label, style: TextStyle(fontWeight: FontWeight.w600, color: fg)),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Radius + "you are about X m away" (FR4). A hint only: the server re-checks.
class _DistanceCard extends StatelessWidget {
  const _DistanceCard({
    required this.radius,
    required this.distance,
    required this.inside,
    required this.locating,
    required this.onRefresh,
  });

  final int radius;
  final double? distance;
  final bool? inside;
  final bool locating;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final color = switch (inside) {
      true => AppColors.success,
      false => AppColors.danger,
      null => AppColors.muted,
    };
    final text = distance == null
        ? (locating ? 'Checking your location...' : 'Distance unknown')
        : 'About ${distance!.round()} m from your teacher';
    final hint = switch (inside) {
      true => 'Looks inside the area. The server confirms when you tap.',
      false => 'Outside allowed area. Move closer to the classroom.',
      null => 'Tap refresh to measure your distance.',
    };
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Icon(Icons.radar, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: Column(
                key: ValueKey('$text|$hint'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    'Radius $radius m · $hint',
                    style: const TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          if (onRefresh != null)
            locating
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : IconButton(
                    tooltip: 'Refresh location',
                    onPressed: onRefresh,
                    icon: const Icon(Icons.my_location),
                  ),
        ],
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message, this.onOpenSettings});

  final String message;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.danger),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.danger, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message, style: const TextStyle(color: AppColors.danger)),
          ),
          if (onOpenSettings != null)
            TextButton(onPressed: onOpenSettings, child: const Text('Open settings')),
        ],
      ),
    );
  }
}
