import 'package:classtrack/features/classes/domain/logic/join_code.dart';
import 'package:flutter/material.dart';
import 'package:classtrack/core/animations/fade_slide_in.dart';
import 'package:classtrack/core/animations/shake.dart';
import 'package:classtrack/features/classes/presentation/screens/scan_join_qr_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:classtrack/core/di/injection.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/core/widgets/primary_button.dart';
import 'package:classtrack/features/classes/presentation/viewmodels/join_class_view_model.dart';

/// #12 Join Class — owner: Member 2
class JoinClassScreen extends StatelessWidget {
  const JoinClassScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<JoinClassViewModel>(),
      child: const _JoinClassView(),
    );
  }
}

class _JoinClassView extends StatefulWidget {
  const _JoinClassView();

  @override
  State<_JoinClassView> createState() => _JoinClassViewState();
}

class _JoinClassViewState extends State<_JoinClassView> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _scanQr() async {
    final vm = context.read<JoinClassViewModel>();
    _focus.unfocus();
    final result = await Navigator.of(context).push<QrScanResult>(
      MaterialPageRoute(builder: (_) => const ScanJoinQrScreen()),
    );
    if (result == null || !mounted) return;
    await vm.joinFromQr(result.rawValue, scanTime: result.latency);
  }

  /// Keeps the hidden text field in sync when the code comes from the QR scan.
  void _syncField(String code) {
    if (_controller.text == code) return;
    _controller.value = TextEditingValue(
      text: code,
      selection: TextSelection.collapsed(offset: code.length),
    );
  }

  void _onChanged(String raw) {
    final code = JoinCode.normalize(raw);
    if (code != raw) {
      _controller.value = TextEditingValue(
        text: code,
        selection: TextSelection.collapsed(offset: code.length),
      );
    }
    context.read<JoinClassViewModel>().setCode(code);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<JoinClassViewModel, JoinClassState>(
      listenWhen: (p, c) => p.code != c.code,
      listener: (context, state) => _syncField(state.code),
      builder: (context, state) {
        final cubit = context.read<JoinClassViewModel>();
        final joined = state.status == JoinStatus.joined;
        return Scaffold(
          appBar: AppBar(title: const Text('Join a class')),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Enter the 6-character code from your teacher',
                    style: TextStyle(color: AppColors.muted, fontSize: 15),
                  ),
                  const SizedBox(height: 20),
                  Shake(
                    trigger: state.status == JoinStatus.failed ? state.error : null,
                    child: _CodeBoxes(
                      code: state.code,
                      focused: !joined,
                      error: state.status == JoinStatus.failed,
                      onTap: () => _focus.requestFocus(),
                      field: TextField(
                        key: const Key('join-code-field'),
                        controller: _controller,
                        focusNode: _focus,
                        autofocus: true,
                        enabled: !joined && state.status != JoinStatus.joining,
                        textCapitalization: TextCapitalization.characters,
                        autocorrect: false,
                        enableSuggestions: false,
                        showCursor: false,
                        maxLength: JoinClassState.codeLength,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
                        ],
                        onChanged: _onChanged,
                        onSubmitted: (_) => cubit.join(),
                        style: const TextStyle(color: Colors.transparent),
                        decoration: const InputDecoration(
                          counterText: '',
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          filled: false,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (!joined)
                    OutlinedButton.icon(
                      key: const Key('scan-qr-button'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.muted,
                        side: const BorderSide(color: AppColors.primaryDark),
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: state.status == JoinStatus.joining ? null : _scanQr,
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text('Scan QR code instead'),
                    ),
                  const SizedBox(height: 16),
                  if (state.status == JoinStatus.failed && state.error != null)
                    _StatusRow(
                      icon: Icons.error_outline,
                      color: AppColors.danger,
                      text: state.error!,
                    ),
                  if (joined)
                    FadeSlideIn(
                      child: _StatusRow(
                        icon: Icons.check_circle,
                        color: AppColors.success,
                        text: state.alreadyJoined
                            ? 'You are already in ${state.className}'
                            : 'Joined ${state.className}',
                      ),
                    ),
                  if (state.scanTime != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'QR read on-device by ML Kit in ${state.scanTime!.inMilliseconds} ms',
                      key: const Key('scan-latency'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                  ],
                  const Spacer(),
                  joined
                      ? PrimaryButton(
                          label: 'Back to my classes',
                          onPressed: () => Navigator.of(context).maybePop(),
                        )
                      : PrimaryButton(
                          label: 'Join class',
                          loading: state.status == JoinStatus.joining,
                          onPressed: state.canJoin ? cubit.join : null,
                        ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Six boxes (design screen 12) on top of an invisible TextField that does the typing.
class _CodeBoxes extends StatelessWidget {
  const _CodeBoxes({
    required this.code,
    required this.focused,
    required this.error,
    required this.onTap,
    required this.field,
  });

  final String code;
  final bool focused;
  final bool error;
  final VoidCallback onTap;
  final Widget field;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 60,
      child: Stack(
        children: [
          Positioned.fill(child: field),
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Row(
                children: List.generate(JoinClassState.codeLength, (i) {
                  final char = i < code.length ? code[i] : '';
                  final active = focused && i == code.length;
                  final borderColor = error
                      ? AppColors.danger
                      : active
                          ? AppColors.primary
                          : AppColors.border;
                  return Expanded(
                    // Implicit animation: the border slides to the next box as you type.
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: EdgeInsets.only(right: i < JoinClassState.codeLength - 1 ? 8 : 0),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor, width: active ? 2 : 1),
                      ),
                      child: Text(
                        char,
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}
