import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cloud/firebase_config.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/controls.dart';
import '../backup/export_action.dart';
import '../sync/sync_controller.dart';
import '../sync/sync_models.dart';
import 'account_status.dart';
import 'auth_service.dart';
import 'email_verification.dart';

/// Sign in / create account / continue as guest, and, once signed in, sync
/// status and account management (sign out, export, delete account).
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authServiceProvider);
    final user = ref.watch(authUserProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: SafeArea(
        child: ContentColumn(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
                Gap.screen, Gap.md, Gap.screen, Gap.xxl),
            children: [
              if (!auth.isConfigured)
                const _NotConfigured()
              else if (user == null)
                const _SignInForm()
              else
                _SignedIn(user: user),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotConfigured extends StatelessWidget {
  const _NotConfigured();

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Guest mode', style: context.text.headlineMedium),
        const SizedBox(height: Gap.md),
        Text(
          'Everything works without an account, and your data stays on this '
          'phone. Cloud backup and sync are available when the app is built '
          'with a Firebase project.',
          style: context.text.bodyLarge,
        ),
        const SizedBox(height: Gap.md),
        Text(
          'To enable them, follow docs/FIREBASE_SETUP.md and rebuild with '
          '--dart-define-from-file=firebase.json.',
          style: context.text.bodyMedium!.copyWith(color: p.textMuted),
        ),
      ],
    );
  }
}

// ── signed out ──────────────────────────────────────────────────────────────

enum _Mode { signIn, register }

class _SignInForm extends ConsumerStatefulWidget {
  const _SignInForm();

  @override
  ConsumerState<_SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends ConsumerState<_SignInForm> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  _Mode _mode = _Mode.signIn;
  bool _busy = false;
  bool _showPassword = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on AuthCancelled {
      // The person closed the Google chooser: nothing to report.
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final auth = ref.read(authServiceProvider);
    // Held now: this form is replaced as soon as the account exists.
    final verification = ref.read(emailVerificationProvider.notifier);
    final register = _mode == _Mode.register;
    await _run(() async {
      if (register) {
        await auth.registerWithEmail(_email.text, _password.text);
        // A failed send does not fail the registration; the signed-in screen
        // shows the problem and offers to send again.
        await verification.send();
      } else {
        await auth.signInWithEmail(_email.text, _password.text);
      }
    });
  }

  Future<void> _forgot() async {
    final email = _email.text.trim();
    if (!_looksLikeEmail(email)) {
      setState(() => _error = 'Enter your email address above, then tap Forgot password.');
      return;
    }
    final auth = ref.read(authServiceProvider);
    await _run(() async {
      await auth.sendPasswordReset(email);
      if (mounted) {
        showMessage(context,
            'If an account exists for $email, a reset link is on its way.');
      }
    });
  }

  static bool _looksLikeEmail(String v) {
    final t = v.trim();
    return t.length >= 5 && t.contains('@') && t.contains('.') && !t.contains(' ');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final register = _mode == _Mode.register;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Back up and sync', style: context.text.headlineMedium),
        ),
        const SizedBox(height: Gap.sm),
        Text(
          'Sign in to keep your study data safe and open it on another phone. '
          'Without an account, everything stays on this phone and keeps working.',
          style: context.text.bodyMedium!.copyWith(color: p.textMuted),
        ),
        const SizedBox(height: Gap.xl),
        SegmentBar<_Mode>(
          options: const [
            (_Mode.signIn, 'Sign in'),
            (_Mode.register, 'Create account'),
          ],
          value: _mode,
          onChanged: (m) => setState(() {
            _mode = m;
            _error = null;
          }),
        ),
        const SizedBox(height: Gap.lg),
        Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _email,
                enabled: !_busy,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (v) =>
                    _looksLikeEmail(v ?? '') ? null : 'Enter a valid email address',
              ),
              const SizedBox(height: Gap.md),
              TextFormField(
                controller: _password,
                enabled: !_busy,
                obscureText: !_showPassword,
                autofillHints: [
                  register ? AutofillHints.newPassword : AutofillHints.password,
                ],
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  helperText: register ? 'At least 6 characters' : null,
                  suffixIcon: IconButton(
                    tooltip: _showPassword ? 'Hide password' : 'Show password',
                    icon: Icon(_showPassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined),
                    onPressed: () => setState(() => _showPassword = !_showPassword),
                  ),
                ),
                validator: (v) => (v ?? '').length >= 6
                    ? null
                    : 'Use at least 6 characters',
              ),
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: Gap.md),
          Semantics(
            liveRegion: true,
            child: Text(_error!,
                style: context.text.bodyMedium!.copyWith(color: p.danger)),
          ),
        ],
        const SizedBox(height: Gap.lg),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const ButtonSpinner()
                : Text(register ? 'Create account' : 'Sign in'),
          ),
        ),
        if (!register)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _busy ? null : _forgot,
              child: const Text('Forgot password?'),
            ),
          ),
        if (FirebaseConfig.googleConfigured) ...[
          const SizedBox(height: Gap.md),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _busy
                  ? null
                  : () => _run(ref.read(authServiceProvider).signInWithGoogle),
              icon: const Icon(Icons.account_circle_outlined),
              label: const Text('Continue with Google'),
            ),
          ),
        ],
        const SizedBox(height: Gap.lg),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).maybePop(),
            child: const Text('Continue as guest'),
          ),
        ),
      ],
    );
  }
}

// ── signed in ───────────────────────────────────────────────────────────────

class _SignedIn extends ConsumerStatefulWidget {
  const _SignedIn({required this.user});
  final AuthUser user;

  @override
  ConsumerState<_SignedIn> createState() => _SignedInState();
}

class _SignedInState extends ConsumerState<_SignedIn> {
  bool _working = false;

  Future<void> _guard(Future<void> Function() action) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      await action();
    } on AuthCancelled {
      // Closed the Google chooser.
    } on AuthFailure catch (e) {
      if (mounted) showMessage(context, e.message);
    } on CloudException catch (e) {
      if (mounted) showMessage(context, e.message);
    } catch (_) {
      if (mounted) showMessage(context, 'That did not work. Please try again.');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _signOut() async {
    var removeLocal = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Sign out?', style: ctx.text.headlineSmall),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your data stays on this phone and keeps working as a guest. '
                'Sign in again to resume syncing.',
                style: ctx.text.bodyMedium,
              ),
              const SizedBox(height: Gap.md),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: removeLocal,
                onChanged: (v) => setLocal(() => removeLocal = v ?? false),
                title: const Text('Also remove this data from this phone'),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Sign out')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    await _guard(() async {
      final notifier = ref.read(syncProvider.notifier);
      if (removeLocal) {
        final unsynced = await notifier.unsyncedCount();
        if (!mounted) return;
        if (unsynced > 0) {
          final go = await confirmDialog(
            context,
            title: 'Some changes are not uploaded',
            message: '${_changes(unsynced)} only on this phone and will be '
                'lost if you remove its data. Cancel, then reconnect or '
                'export your data to keep them.',
            confirmLabel: 'Remove anyway',
            destructive: true,
          );
          if (!go || !mounted) return;
        }
      }
      await notifier.signOut(removeLocalData: removeLocal);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    });
  }

  Future<void> _deleteAccount() async {
    final user = widget.user;
    final needsPassword = user.usesPassword && !user.usesGoogle;
    // Null when cancelled.
    final password = await showDialog<String>(
      context: context,
      builder: (_) => _DeleteAccountDialog(needsPassword: needsPassword),
    );
    if (password == null || !mounted) return;
    // Held now: this view is gone once the account is.
    final messenger = ScaffoldMessenger.of(context);
    void failed(String why) =>
        showMessageOn(messenger, '$why Your account was not deleted.');
    await _guard(() async {
      try {
        await ref
            .read(syncProvider.notifier)
            .deleteAccount(password: needsPassword ? password : null);
        showMessageOn(
            messenger, 'Account deleted. Your data is still on this phone.');
      } on AuthCancelled {
        rethrow;
      } on AuthFailure catch (e) {
        failed(e.message);
      } on CloudException catch (e) {
        failed(e.message);
      } catch (_) {
        failed('That did not work.');
      }
    });
  }

  Future<void> _resolveConflict(bool merge) => _guard(() =>
      ref.read(syncProvider.notifier).resolveOwnerConflict(merge: merge));

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final user = widget.user;
    final sync = ref.watch(syncProvider);
    final verification = ref.watch(emailVerificationProvider);
    final needsVerification = user.usesPassword &&
        !user.usesGoogle &&
        !user.emailVerified &&
        user.email != null &&
        !(verification.uid == user.uid && verification.verified);
    final subtitle = <String>[
      if (user.usesGoogle) 'Signed in with Google' else 'Signed in with email',
      if (sync.pending > 0) '${sync.pending} change${sync.pending == 1 ? '' : 's'} waiting to upload',
    ].join('. ');

    return AbsorbPointer(
      absorbing: _working,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(user.label, style: context.text.headlineSmall),
          ),
          const SizedBox(height: Gap.xs),
          Text(subtitle, style: context.text.bodySmall),
          if (sync.ownerConflict)
            _OwnerConflict(user: user, onResolve: _resolveConflict),
          if (needsVerification)
            _VerifyEmail(key: ValueKey(user.uid), user: user),
          const SectionTitle('Sync'),
          ListRow(
            title: describeSync(sync),
            subtitle: sync.message,
            subtitleStyle: context.text.bodySmall!.copyWith(
              color: sync.phase == SyncPhase.error ? p.danger : p.textMuted,
            ),
            trailing: sync.phase == SyncPhase.syncing
                ? const SizedBox(width: 24, height: 24, child: ButtonSpinner())
                : TextButton(
                    onPressed: sync.ownerConflict
                        ? null
                        : () => ref.read(syncProvider.notifier).syncNow(),
                    child: const Text('Sync now'),
                  ),
            divider: false,
          ),
          Padding(
            padding: const EdgeInsets.only(top: Gap.sm),
            child: Text(
              'Changes are saved on this phone first and upload in the '
              'background, so the app works offline. If you edit the same '
              'item on two phones, the most recent edit wins.',
              style: context.text.bodySmall!.copyWith(color: p.textMuted),
            ),
          ),
          const SectionTitle('Your data'),
          ListRow(
            title: 'Export my data',
            subtitle: 'Save a JSON copy of everything',
            leading: const Icon(Icons.upload_file_rounded),
            onTap: () => _guard(() => shareBackup(ref)),
            divider: false,
          ),
          const SectionTitle('Account'),
          ListRow(
            title: 'Sign out',
            leading: const Icon(Icons.logout_rounded),
            onTap: _signOut,
          ),
          ListRow(
            title: 'Delete account and cloud data',
            titleStyle: context.text.titleMedium!.copyWith(color: p.danger),
            leading: Icon(Icons.delete_forever_outlined, color: p.danger),
            onTap: _deleteAccount,
            divider: false,
          ),
          if (_working)
            const Padding(
              padding: EdgeInsets.all(Gap.xl),
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}

String _changes(int n) => n == 1 ? '1 change exists' : '$n changes exist';

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({required this.needsPassword});
  final bool needsPassword;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  // Owned by the dialog so it outlives the closing animation.
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Delete your account?', style: context.text.headlineSmall),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'This permanently deletes your account and the cloud copy of '
            'your data. Data on this phone is kept and keeps working as a '
            'guest. This cannot be undone.',
            style: context.text.bodyMedium,
          ),
          if (widget.needsPassword) ...[
            const SizedBox(height: Gap.md),
            TextField(
              controller: _password,
              obscureText: true,
              decoration:
                  const InputDecoration(labelText: 'Confirm your password'),
            ),
          ] else
            Padding(
              padding: const EdgeInsets.only(top: Gap.md),
              child: Text('You will be asked to confirm with Google.',
                  style: context.text.bodySmall),
            ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        TextButton(
          onPressed: () => Navigator.pop(context, _password.text),
          style: TextButton.styleFrom(foregroundColor: context.pal.danger),
          child: const Text('Delete account'),
        ),
      ],
    );
  }
}

/// Shown to email/password accounts until the address is verified. Syncing
/// does not depend on it.
class _VerifyEmail extends ConsumerStatefulWidget {
  const _VerifyEmail({super.key, required this.user});
  final AuthUser user;

  @override
  ConsumerState<_VerifyEmail> createState() => _VerifyEmailState();
}

class _VerifyEmailState extends ConsumerState<_VerifyEmail>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(_checkQuietly);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from the mail app after tapping the link.
    if (state == AppLifecycleState.resumed) _checkQuietly();
  }

  void _checkQuietly() {
    if (!mounted) return;
    ref.read(emailVerificationProvider.notifier).check(quiet: true);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final email = widget.user.email!;
    final all = ref.watch(emailVerificationProvider);
    // Ignore anything left over from another account.
    final v =
        all.uid == widget.user.uid ? all : const EmailVerificationState();
    final notifier = ref.read(emailVerificationProvider.notifier);
    final waiting = v.secondsLeft > 0;

    return Padding(
      padding: const EdgeInsets.only(top: Gap.lg),
      child: Container(
        padding: const EdgeInsets.all(Gap.lg),
        decoration: BoxDecoration(
          border: Border.all(color: p.mark, width: 1.75),
          borderRadius: BorderRadius.circular(Radii.md),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Verify your email', style: context.text.titleMedium),
            const SizedBox(height: Gap.sm),
            Text(
              v.sent
                  ? 'A link was sent to $email. Open it, then tap '
                      '"I\'ve verified". If you cannot find it, check Spam.'
                  : 'Confirm that $email is yours by opening a link we email '
                      'to you. Check Spam if it does not arrive.',
              style: context.text.bodyMedium,
            ),
            if (v.error != null) ...[
              const SizedBox(height: Gap.sm),
              Semantics(
                liveRegion: true,
                child: Text(v.error!,
                    style:
                        context.text.bodyMedium!.copyWith(color: p.danger)),
              ),
            ],
            const SizedBox(height: Gap.md),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: v.sending || waiting ? null : notifier.send,
                child: v.sending
                    ? const ButtonSpinner()
                    : Text(waiting
                        ? 'Resend email (${v.secondsLeft} s)'
                        : v.sent
                            ? 'Resend email'
                            : 'Send verification email'),
              ),
            ),
            const SizedBox(height: Gap.sm),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: v.checking ? null : () => notifier.check(),
                child: const Text('I\'ve verified'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Signed in as a different account than the one this phone's data belongs
/// to: never merge silently.
class _OwnerConflict extends ConsumerWidget {
  const _OwnerConflict({required this.user, required this.onResolve});
  final AuthUser user;

  /// Runs the choice with progress and error reporting.
  final Future<void> Function(bool merge) onResolve;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(top: Gap.lg),
      child: Container(
        padding: const EdgeInsets.all(Gap.lg),
        decoration: BoxDecoration(
          border: Border.all(color: p.mark, width: 1.75),
          borderRadius: BorderRadius.circular(Radii.md),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('This phone holds another account\'s data',
                style: context.text.titleMedium),
            const SizedBox(height: Gap.sm),
            Text(
              'Keep it to add it to ${user.label}, or replace it with what is '
              'already saved in this account. Nothing syncs until you choose.',
              style: context.text.bodyMedium,
            ),
            const SizedBox(height: Gap.md),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => onResolve(true),
                child: const Text('Keep and add to this account'),
              ),
            ),
            const SizedBox(height: Gap.sm),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () async {
                  final unsynced = await ref
                      .read(syncProvider.notifier)
                      .localChangeCount();
                  if (!context.mounted) return;
                  final warning = unsynced > 0
                      ? ' ${_changes(unsynced)} only on this phone and will '
                          'be lost.'
                      : '';
                  final ok = await confirmDialog(
                    context,
                    title: 'Replace data on this phone?',
                    message: 'The data on this phone is removed and replaced '
                        'with ${user.label}\'s cloud data.$warning This '
                        'cannot be undone.',
                    confirmLabel: 'Replace',
                    destructive: true,
                  );
                  if (ok) await onResolve(false);
                },
                child: const Text('Replace with this account\'s data'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
