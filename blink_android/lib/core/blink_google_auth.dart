import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:url_launcher/url_launcher.dart';
import 'blink_auth_api.dart';

class BlinkGoogleAuth {
  static const _webClientId = '552668166392-rb8ri7neueob8vgcq1q9maldbbmn32a2.apps.googleusercontent.com';
  static Future<void>? _initialization;

  static Future<bool> signIn(BuildContext context) async {
    final google = GoogleSignIn.instance;
    try {
      _initialization ??= google.initialize(serverClientId: _webClientId);
      await _initialization;
    } catch (_) {
      _initialization = null;
      throw const BlinkAuthException('Google sign-in could not initialize.');
    }
    if (!context.mounted) return false;
    try {
      final account = await google.authenticate();
      final credential = account.authentication.idToken;
      if (credential == null || credential.isEmpty) {
        throw const BlinkAuthException('Google did not return a sign-in credential.');
      }
      if (!context.mounted) return false;
      var result = await BlinkAuthApi.googleLogin(credential: credential);
      if (!context.mounted) return false;
      if (result['requiresPhone'] == true || result['requiresPassword'] == true) {
        final needsPhone = result['requiresPhone'] == true;
        final value = await showDialog<String>(
          context: context,
          builder: (_) => _GoogleCompletionDialog(needsPhone: needsPhone),
        );
        if (value == null || !context.mounted) return false;
        result = await BlinkAuthApi.googleLogin(
          credential: credential,
          phoneNumber: needsPhone ? value : null,
          password: needsPhone ? null : value,
          acceptTerms: needsPhone,
        );
      }
      if (result['id'] is! String) {
        throw const BlinkAuthException('Google sign-in could not complete. Please try again.');
      }
      return true;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return false;
      throw const BlinkAuthException('Google sign-in failed. Check your Google account and Android signing configuration.');
    } finally {
      // The Blink JWT is the app session. Do not retain a Google SDK session.
      try { await google.signOut(); } catch (_) {}
    }
  }
}

class _GoogleCompletionDialog extends StatefulWidget {
  const _GoogleCompletionDialog({required this.needsPhone});
  final bool needsPhone;
  @override
  State<_GoogleCompletionDialog> createState() => _GoogleCompletionDialogState();
}

class _GoogleCompletionDialogState extends State<_GoogleCompletionDialog> {
  final _controller = TextEditingController();
  bool _accepted = false;
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final valid = widget.needsPhone
        ? _accepted && RegExp(r'^\+?[0-9]{10,15}$').hasMatch(_controller.text.trim())
        : _controller.text.length >= 8 && _controller.text.length <= 72;
    return AlertDialog(
      title: Text(widget.needsPhone ? 'Complete your Blink profile' : 'Link your Blink account'),
      content: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.needsPhone ? 'Enter your real phone number to finish creating your account.' : 'Confirm your existing Blink password to securely link Google.'),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            onChanged: (_) => setState(() {}),
            keyboardType: widget.needsPhone ? TextInputType.phone : TextInputType.visiblePassword,
            obscureText: !widget.needsPhone,
            decoration: InputDecoration(labelText: widget.needsPhone ? 'Phone number' : 'Blink password'),
          ),
          if (widget.needsPhone) ...[
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _accepted,
              title: const Text('I accept the Terms of Service and Privacy Policy.'),
              onChanged: (value) => setState(() => _accepted = value ?? false),
            ),
            Wrap(children: [
              TextButton(onPressed: () => launchUrl(Uri.parse('https://techninxa.com/terms'), mode: LaunchMode.externalApplication), child: const Text('Terms')),
              TextButton(onPressed: () => launchUrl(Uri.parse('https://techninxa.com/privacy'), mode: LaunchMode.externalApplication), child: const Text('Privacy')),
            ]),
          ],
        ],
      )),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: valid ? () => Navigator.pop(context, widget.needsPhone ? _controller.text.trim() : _controller.text) : null, child: Text(widget.needsPhone ? 'Create account' : 'Link and sign in')),
      ],
    );
  }
}
