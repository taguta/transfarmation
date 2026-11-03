import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/responsive.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_theme.dart';
import '../../domain/phone_number.dart';

/// Sign in with a phone number: the farmer enters their number, Firebase sends
/// a six digit code by SMS, and entering it signs them in. The first time a
/// number is used, an account is created for it.
class PhoneSignInScreen extends StatefulWidget {
  const PhoneSignInScreen({super.key});

  @override
  State<PhoneSignInScreen> createState() => _PhoneSignInScreenState();
}

class _PhoneSignInScreenState extends State<PhoneSignInScreen> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _sentTo;

  // Mobile: the id Firebase gives us to pair with the code.
  String? _verificationId;
  int? _resendToken;
  // Web: the object that checks the code.
  ConfirmationResult? _webConfirmation;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  String _message(String code) => switch (code) {
    'invalid-phone-number' => 'That phone number does not look right.',
    'too-many-requests' => 'Too many attempts. Please wait a while and try again.',
    'quota-exceeded' => 'We cannot send more codes right now. Please try again later.',
    'invalid-verification-code' => 'That code is not right. Check the SMS and try again.',
    'session-expired' || 'code-expired' => 'That code has expired. Ask for a new one.',
    'network-request-failed' => 'No connection. Check your internet and try again.',
    'user-disabled' => 'This account has been disabled.',
    _ => 'Could not sign in with this number. Please try again.',
  };

  Future<void> _sendCode() async {
    final number = normalisePhoneNumber(_phone.text);
    if (number == null) {
      setState(() => _error = 'Enter your number, for example 0771 234 567.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final auth = FirebaseAuth.instance;
      if (kIsWeb) {
        _webConfirmation = await auth.signInWithPhoneNumber(number);
        if (mounted) setState(() => _sentTo = number);
      } else {
        await auth.verifyPhoneNumber(
          phoneNumber: number,
          forceResendingToken: _resendToken,
          timeout: const Duration(seconds: 60),
          // Android may read the SMS itself and finish the sign-in.
          verificationCompleted: (credential) async {
            try {
              await auth.signInWithCredential(credential);
              if (mounted) context.go('/home');
            } on FirebaseAuthException catch (e) {
              if (mounted) setState(() => _error = _message(e.code));
            }
          },
          verificationFailed: (e) {
            if (mounted) {
              setState(() {
                _error = _message(e.code);
                _busy = false;
              });
            }
          },
          codeSent: (id, token) {
            if (!mounted) return;
            setState(() {
              _verificationId = id;
              _resendToken = token;
              _sentTo = number;
              _busy = false;
            });
          },
          codeAutoRetrievalTimeout: (id) => _verificationId = id,
        );
        // verifyPhoneNumber returns before the SMS is sent; the callbacks above
        // end the busy state.
        return;
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = _message(e.code));
    } catch (_) {
      if (mounted) setState(() => _error = _message(''));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _confirm() async {
    final code = _code.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'Enter the 6 digit code from the SMS.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (kIsWeb) {
        await _webConfirmation!.confirm(code);
      } else {
        final credential = PhoneAuthProvider.credential(
          verificationId: _verificationId!,
          smsCode: code,
        );
        await FirebaseAuth.instance.signInWithCredential(credential);
      }
      if (mounted) context.go('/home');
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = _message(e.code));
    } catch (_) {
      if (mounted) setState(() => _error = _message(''));
    }
    if (mounted) setState(() => _busy = false);
  }

  void _changeNumber() => setState(() {
    _sentTo = null;
    _verificationId = null;
    _webConfirmation = null;
    _code.clear();
    _error = null;
  });

  @override
  Widget build(BuildContext context) {
    final codeStep = _sentTo != null;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/login'),
        ),
      ),
      body: SafeArea(
        child: ResponsiveCenter(
          maxWidth: Breakpoints.formWidth,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  codeStep ? 'Enter the code' : 'Sign in with your phone',
                  style: AppTextStyles.h1.copyWith(color: Palette.textPrimary),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  codeStep
                      ? 'We sent a 6 digit code by SMS to $_sentTo.'
                      : 'We will send you a code by SMS. Standard message rates may apply.',
                  style: AppTextStyles.bodyMd.copyWith(color: Palette.textSecondary),
                ),
                const SizedBox(height: AppSpacing.xxl),
                if (!codeStep)
                  TextField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Phone number',
                      hintText: '0771 234 567',
                      prefixIcon: Icon(Icons.phone_rounded),
                    ),
                    onSubmitted: (_) => _busy ? null : _sendCode(),
                  )
                else
                  TextField(
                    controller: _code,
                    keyboardType: TextInputType.number,
                    autofocus: true,
                    maxLength: 6,
                    decoration: const InputDecoration(
                      labelText: 'Code',
                      prefixIcon: Icon(Icons.sms_rounded),
                    ),
                    onSubmitted: (_) => _busy ? null : _confirm(),
                  ),
                if (_error != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(_error!, style: AppTextStyles.bodySm.copyWith(color: AppColors.error)),
                ],
                const SizedBox(height: AppSpacing.xl),
                SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _busy ? null : (codeStep ? _confirm : _sendCode),
                    child: _busy
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                          )
                        : Text(codeStep ? 'Sign In' : 'Send code'),
                  ),
                ),
                if (codeStep) ...[
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    onPressed: _busy ? null : _sendCode,
                    child: const Text('Send the code again'),
                  ),
                  TextButton(
                    onPressed: _busy ? null : _changeNumber,
                    child: const Text('Use a different number'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
