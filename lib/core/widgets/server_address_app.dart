import 'package:flutter/material.dart';
import 'package:classtrack/core/config/server_address.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/core/widgets/app_logo.dart';
import 'package:classtrack/core/widgets/app_text_field.dart';
import 'package:classtrack/core/widgets/primary_button.dart';

/// First screen of the test APK: asks for the IP address of the laptop that
/// runs the backend, and continues only once the laptop answers.
class ServerAddressApp extends StatelessWidget {
  const ServerAddressApp({
    super.key,
    required this.onConnected,
    this.initialHost = '',
    this.isReachable = ServerAddress.isReachable,
  });

  final String initialHost;
  final Future<void> Function(String host) onConnected;
  final Future<bool> Function(String host) isReachable;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ClassTrack',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: _ServerAddressScreen(
        initialHost: initialHost,
        onConnected: onConnected,
        isReachable: isReachable,
      ),
    );
  }
}

class _ServerAddressScreen extends StatefulWidget {
  const _ServerAddressScreen({
    required this.initialHost,
    required this.onConnected,
    required this.isReachable,
  });

  final String initialHost;
  final Future<void> Function(String host) onConnected;
  final Future<bool> Function(String host) isReachable;

  @override
  State<_ServerAddressScreen> createState() => _ServerAddressScreenState();
}

class _ServerAddressScreenState extends State<_ServerAddressScreen> {
  final _form = GlobalKey<FormState>();
  late final _host = TextEditingController(text: widget.initialHost);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _host.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    if (!_form.currentState!.validate()) return;
    final host = ServerAddress.parse(_host.text)!;
    setState(() {
      _busy = true;
      _error = null;
    });
    if (await widget.isReachable(host)) {
      await widget.onConnected(host);
      return;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = 'Could not reach the laptop. Check that run.bat is running and that the '
          'phone and the laptop are on the same Wi-Fi.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const SizedBox(height: 24),
              const Center(child: AppLogo(size: 72, hero: false)),
              const SizedBox(height: 24),
              const Text(
                'Connect to the laptop',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              const Text(
                'Start run.bat on the laptop, then type the IP address it shows.',
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 20),
              AppTextField(
                controller: _host,
                label: 'Laptop IP address',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (v) =>
                    ServerAddress.parse(v ?? '') == null ? 'Example: 192.168.1.6' : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: AppColors.danger)),
              ],
              const SizedBox(height: 24),
              PrimaryButton(label: 'Connect', loading: _busy, onPressed: _connect),
            ],
          ),
        ),
      ),
    );
  }
}
