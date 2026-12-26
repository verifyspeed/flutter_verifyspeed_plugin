import 'package:flutter/material.dart';
import 'package:flutter_verifyspeed_plugin/flutter_verifyspeed_plugin.dart';
import 'package:flutter_verifyspeed_plugin_example/backend/backend.dart';
import 'package:flutter_verifyspeed_plugin_example/extensions/extensions.dart';
import 'package:flutter_verifyspeed_plugin_example/home/pending_verification_view.dart';
import 'package:flutter_verifyspeed_plugin_example/widgets/widgets.dart';

/// Continues a message verification from before the app was restarted.
class LastVerificationCard extends StatefulWidget {
  const LastVerificationCard({
    required this.plugin,
    required this.backend,
    required this.onOpenAgain,
    super.key,
  });

  final VerifySpeedPlugin plugin;
  final Backend backend;
  final ValueChanged<InterruptedSessionPending> onOpenAgain;

  @override
  State<LastVerificationCard> createState() => _LastVerificationCardState();
}

class _LastVerificationCardState extends State<LastVerificationCard> {
  InterruptedSessionPending? _pending;
  String? _token;
  String? _phoneNumber;
  String? _error;

  @override
  void initState() {
    super.initState();
    _continue();
  }

  Future<void> _continue() async {
    try {
      // The plugin gives a token only once, so it is kept for another try.
      final token = _token ??= await _findToken();
      final phoneNumber = token == null
          ? null
          : await widget.backend.verifiedPhoneNumber(token);

      _show(phoneNumber: phoneNumber);
    } on VerifySpeedException catch (error) {
      debugPrint('$error');
      _show(error: error.type.text);
    } on BackendException catch (error) {
      _show(error: error.message);
    }
  }

  Future<String?> _findToken() async {
    final session = await widget.plugin.continueVerification(
      isActive: () => mounted,
      onPending: (session) => setState(() => _pending = session),
    );

    return session?.token;
  }

  void _show({String? phoneNumber, String? error}) {
    if (!mounted) return;

    setState(() {
      _error = error;
      _pending = null;
      _phoneNumber = phoneNumber;
    });
  }

  void _retry() {
    setState(() => _error = null);
    _continue();
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    final pending = _pending;
    final phoneNumber = _phoneNumber;

    if (error == null && phoneNumber == null && pending == null) {
      return const SizedBox.shrink();
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: error != null
              ? RetryView(error: error, onRetry: _retry)
              : pending != null
              ? PendingVerificationView(
                  session: pending,
                  onOpenAgain: widget.onOpenAgain,
                )
              : Text('Verified: $phoneNumber'),
        ),
      ),
    );
  }
}
