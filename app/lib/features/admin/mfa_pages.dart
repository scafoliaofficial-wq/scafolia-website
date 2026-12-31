import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/state_views.dart';
import '../../shared/url_opener.dart';
import 'mfa_repository.dart';
import '../../core/touch_text_menu.dart';

/// Shared "enter the 6-digit code" box with a submit button.
class _CodeForm extends StatefulWidget {
  const _CodeForm({required this.buttonLabel, required this.onSubmit});

  final String buttonLabel;
  final Future<void> Function(String code) onSubmit;

  @override
  State<_CodeForm> createState() => _CodeFormState();
}

class _CodeFormState extends State<_CodeForm> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSubmit(_code.text.trim());
    } on MfaException catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
        _code.clear();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            contextMenuBuilder: touchTextMenu,
            key: const Key('mfa-code'),
            controller: _code,
            decoration: const InputDecoration(labelText: '6-digit code'),
            keyboardType: TextInputType.number,
            maxLength: 6,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onFieldSubmitted: (_) => _submit(),
            validator: validateMfaCode,
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(widget.buttonLabel),
          ),
        ],
      ),
    );
  }
}

Widget _card(BuildContext context, List<Widget> children) => Scaffold(
  body: Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  ),
);

/// First-time setup (`/admin/mfa/enroll`): add the account to an authenticator
/// app with the key or link, then confirm with a code.
class MfaEnrollPage extends ConsumerStatefulWidget {
  const MfaEnrollPage({super.key, this.redirectTo = '/admin'});
  final String redirectTo;

  @override
  ConsumerState<MfaEnrollPage> createState() => _MfaEnrollPageState();
}

class _MfaEnrollPageState extends ConsumerState<MfaEnrollPage> {
  late Future<MfaEnrollment> _enrollment;

  @override
  void initState() {
    super.initState();
    _enrollment = ref.read(mfaRepositoryProvider).enroll();
  }

  void _retry() =>
      setState(() => _enrollment = ref.read(mfaRepositoryProvider).enroll());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MfaEnrollment>(
      future: _enrollment,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(body: LoadingView(message: 'Preparing setup'));
        }
        if (snap.hasError) {
          return Scaffold(
            body: ErrorView(
              message: 'Could not start two-step setup.',
              onRetry: _retry,
            ),
          );
        }
        final e = snap.data!;
        final theme = Theme.of(context);
        return _card(context, [
          Text(
            'Set up two-step verification',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          const Text(
            '1. Open an authenticator app (Google Authenticator, Authy, 1Password...).\n'
            '2. Add an account using the key below.\n'
            '3. Enter the 6-digit code the app shows.',
          ),
          const SizedBox(height: 16),
          Text('Setup key', style: theme.textTheme.labelLarge),
          Row(
            children: [
              Expanded(
                child: SelectableText(
                  contextMenuBuilder: touchTextMenu,
                  e.secret,
                  key: const Key('mfa-secret'),
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 16),
                ),
              ),
              IconButton(
                tooltip: 'Copy key',
                icon: const Icon(Icons.copy),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: e.secret));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(content: Text('Key copied')),
                      );
                  }
                },
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.open_in_new),
              label: const Text('Open in authenticator app'),
              onPressed: () => ref.read(urlOpenerProvider)(Uri.parse(e.uri)),
            ),
          ),
          const SizedBox(height: 8),
          _CodeForm(
            buttonLabel: 'Verify and continue',
            onSubmit: (code) async {
              await ref.read(mfaRepositoryProvider).confirm(e.factorId, code);
              if (context.mounted) context.go(widget.redirectTo);
            },
          ),
        ]);
      },
    );
  }
}

/// Code check at sign-in (`/admin/mfa`) for admins who already have an app.
class MfaChallengePage extends ConsumerStatefulWidget {
  const MfaChallengePage({super.key, this.redirectTo = '/admin'});
  final String redirectTo;

  @override
  ConsumerState<MfaChallengePage> createState() => _MfaChallengePageState();
}

class _MfaChallengePageState extends ConsumerState<MfaChallengePage> {
  // Looked up once. Creating it inside build would restart the lookup on every
  // rebuild and wipe a half-typed code.
  late final Future<String?> _factorId = ref
      .read(mfaRepositoryProvider)
      .verifiedFactorId();

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(mfaRepositoryProvider);
    return FutureBuilder<String?>(
      future: _factorId,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(body: LoadingView());
        }
        final factorId = snap.data;
        if (snap.hasError) {
          return const Scaffold(
            body: ErrorView(message: 'Could not load two-step verification.'),
          );
        }
        if (factorId == null) {
          // No authenticator yet: send them to set one up.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) context.go('/admin/mfa/enroll');
          });
          return const Scaffold(body: LoadingView());
        }
        return _card(context, [
          Text(
            'Two-step verification',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          const Text('Enter the 6-digit code from your authenticator app.'),
          const SizedBox(height: 12),
          _CodeForm(
            buttonLabel: 'Verify',
            onSubmit: (code) async {
              await repo.confirm(factorId, code);
              if (context.mounted) context.go(widget.redirectTo);
            },
          ),
        ]);
      },
    );
  }
}
