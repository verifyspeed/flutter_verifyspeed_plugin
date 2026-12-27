import 'package:flutter/material.dart';
import 'package:flutter_verifyspeed_plugin/flutter_verifyspeed_plugin.dart';
import 'package:flutter_verifyspeed_plugin_example/backend/backend.dart';
import 'package:flutter_verifyspeed_plugin_example/extensions/extensions.dart';
import 'package:flutter_verifyspeed_plugin_example/verification/views.dart';
import 'package:flutter_verifyspeed_plugin_example/widgets/widgets.dart';

enum _Step {
  start,
  loading,
  waiting,
  disconnected,
  code,
  notConfirmed,
  verified,
}

/// One verification, from the first tap to the verified phone number.
class VerificationPage extends StatefulWidget {
  const VerificationPage({
    required this.method,
    required this.plugin,
    required this.backend,
    this.interrupted,
    super.key,
  });

  final VerifySpeedMethod method;
  final VerifySpeedPlugin plugin;
  final Backend backend;

  /// A message verification from before a restart, to open it again.
  final Verification? interrupted;

  @override
  State<VerificationPage> createState() => _VerificationPageState();
}

class _VerificationPageState extends State<VerificationPage> {
  final _phoneNumber = TextEditingController();
  final _code = TextEditingController();

  /// Null if no verification is running.
  Verification? _verification;

  /// The plugin gives a token only once, so it is kept for another try.
  String? _token;
  _Step _step = _Step.start;
  String _verifiedPhoneNumber = '';
  String? _error;
  bool _isPending = false;

  bool get _needsPhoneNumber => widget.method.methodName.endsWith('otp');

  @override
  void initState() {
    super.initState();

    final interrupted = widget.interrupted;

    if (interrupted != null) _openMessenger(interrupted);
  }

  @override
  void dispose() {
    _stop();
    _phoneNumber.dispose();
    _code.dispose();

    super.dispose();
  }

  void _show(_Step step, {String? error, bool isPending = false}) {
    if (!mounted) return;

    setState(() {
      _step = step;
      _error = error;
      _isPending = isPending;
    });
  }

  bool _isRunning(Verification verification) =>
      mounted && _verification == verification;

  Future<void> _start() async {
    _show(_Step.loading);

    try {
      final verification = await widget.backend.createVerification(
        methodName: widget.method.methodName,
        phoneNumber: _needsPhoneNumber ? _phoneNumber.text.trim() : null,
      );

      if (!mounted) return;

      if (verification.deepLink == null) {
        _verification = verification;
        _code.clear();
        _show(_Step.code);
      } else {
        await _openMessenger(verification);
      }
    } on BackendException catch (error) {
      _end(error: error.message);
    }
  }

  /// Also opens the same verification again. Then the earlier call ends with
  /// `cancelled`, which is ignored because its verification is not current.
  Future<void> _openMessenger(Verification opened) async {
    final deepLink = opened.deepLink;

    if (deepLink == null) return;

    final verification = Verification(
      deepLink: deepLink,
      verificationKey: opened.verificationKey,
      expiresAt: opened.expiresAt,
    );

    _verification = verification;
    _show(_Step.waiting);

    try {
      final token = await widget.plugin.verifyWithDeepLink(
        deepLink: deepLink,
        verificationKey: verification.verificationKey,
        onPending: () {
          if (_isRunning(verification)) _show(_Step.waiting, isPending: true);
        },
      );

      if (!_isRunning(verification)) return;

      await _finish(token);
    } on VerifySpeedException catch (error) {
      if (!_isRunning(verification)) return;

      await _onMessageError(verification, error);
    }
  }

  Future<void> _onMessageError(
    Verification verification,
    VerifySpeedException error,
  ) async {
    debugPrint('$error');

    switch (error.type) {
      case .cancelled:
        _end();
      case .interrupted:
        await _continue(verification);
      case .network || .server || .rateLimited:
        _show(_Step.disconnected, error: error.type.text);
      default:
        _end(error: error.type.text);
    }
  }

  Future<void> _continue(Verification verification) async {
    _show(_Step.waiting);

    try {
      final session = await widget.plugin.continueVerification(
        isActive: () => _isRunning(verification),
        onPending: (_) => _show(_Step.waiting, isPending: true),
      );

      if (!_isRunning(verification)) return;

      if (session == null) {
        _end(error: VerifySpeedErrorType.verificationTimedOut.text);
      } else {
        await _finish(session.token);
      }
    } on VerifySpeedException catch (error) {
      if (!_isRunning(verification)) return;

      await _onMessageError(verification, error);
    }
  }

  Future<void> _validateCode(Verification verification) async {
    _show(_Step.loading);

    try {
      final token = await widget.plugin.validateOtp(
        otpCode: _code.text,
        verificationKey: verification.verificationKey,
      );

      await _finish(token);
    } on VerifySpeedException catch (error) {
      debugPrint('$error');

      switch (error.type) {
        case .invalidOtp || .network || .server || .rateLimited:
          _show(_Step.code, error: error.type.text);
        default:
          _end(error: error.type.text);
      }
    }
  }

  /// Your app sends the token to your server, and gets back who the user is.
  Future<void> _finish(String token) async {
    _verification = null;
    _token = token;
    _show(_Step.loading);

    try {
      _verifiedPhoneNumber = await widget.backend.verifiedPhoneNumber(token);
      _show(_Step.verified);
    } on BackendException catch (error) {
      _show(_Step.notConfirmed, error: error.message);
    }
  }

  void _end({String? error}) {
    _verification = null;
    _show(_Step.start, error: error);
  }

  void _stop() {
    final verification = _verification;

    if (verification == null) return;

    _verification = null;
    widget.plugin.cancel(verificationKey: verification.verificationKey);
  }

  void _cancel() {
    _stop();
    _end();
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    final verification = _verification;
    final token = _token;

    return Scaffold(
      appBar: AppBar(title: Text(widget.method.displayName)),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (error != null) ...[ErrorText(error), const SizedBox(height: 16)],
          switch (_step) {
            _Step.loading => const LoadingView(),
            _Step.start when _needsPhoneNumber => InputView(
              label: 'Phone number, with + and country code',
              button: 'Send code',
              controller: _phoneNumber,
              onSubmitted: _start,
            ),
            _Step.start => FilledButton(
              onPressed: _start,
              child: Text('Open ${widget.method.displayName}'),
            ),
            _Step.waiting => WaitingView(
              isPending: _isPending,
              expiresAt: verification?.expiresAt,
              onCancel: _cancel,
              messenger: widget.method.displayName,
              onOpenAgain: () {
                if (verification != null) _openMessenger(verification);
              },
            ),
            _Step.disconnected => DisconnectedView(
              onCancel: _cancel,
              onCheckAgain: () {
                if (verification != null) _continue(verification);
              },
            ),
            _Step.code => InputView(
              label: 'Code',
              button: 'Verify',
              controller: _code,
              onSubmitted: () {
                if (verification != null) _validateCode(verification);
              },
            ),
            _Step.notConfirmed => FilledButton(
              onPressed: () {
                if (token != null) _finish(token);
              },
              child: const Text('Try again'),
            ),
            _Step.verified => VerifiedView(phoneNumber: _verifiedPhoneNumber),
          },
        ],
      ),
    );
  }
}
