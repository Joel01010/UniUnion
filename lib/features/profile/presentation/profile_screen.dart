import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:vit_chennai_student_utility/core/config/app_config.dart';
import 'package:vit_chennai_student_utility/core/data/data_seeder.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../auth/data/services/firebase_account_deletion_service.dart';
import '../../auth/domain/repositories/auth_service.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import 'providers/user_provider.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  /// Non-null while the account is being deleted; shown over the screen.
  String? _deletionStep;

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  static String _errorText(Object e) =>
      e.toString().replaceFirst(RegExp(r'^(Exception|Bad state): '), '');

  Future<void> _openUrl(String url) async {
    final ok = await launchUrl(Uri.parse(url),
        mode: LaunchMode.externalApplication);
    if (!ok) _showSnack("Couldn't open $url");
  }

  Future<void> _editDisplayName() async {
    final user = ref.read(authServiceProvider).currentUser;
    if (user == null) return;

    final newName = await showDialog<String>(
      context: context,
      builder: (context) => _DisplayNameDialog(initial: user.displayName ?? ''),
    );
    if (newName == null || newName == (user.displayName ?? '')) return;

    try {
      await user.updateDisplayName(newName);
      await user.reload();
      final refreshed = ref.read(authServiceProvider).currentUser ?? user;
      await ref.read(userRepositoryProvider).updateDisplayName(refreshed, newName);
      if (mounted) setState(() {});
      _showSnack('Name updated');
    } catch (e) {
      _showSnack("Couldn't update your name: ${_errorText(e)}");
    }
  }

  Future<String?> _promptPassword() {
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const _PasswordDialog(),
    );
  }

  Future<void> _deleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => const _DeleteAccountDialog(),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletionStep = 'Starting…');
    try {
      await ref.read(accountDeletionServiceProvider).deleteAccount(
            passwordPrompt: _promptPassword,
            onProgress: (step) {
              if (mounted) setState(() => _deletionStep = step);
            },
          );
      // Signed out now: the router redirects to /login on the auth change.
    } on ReauthenticationCancelledException {
      if (mounted) setState(() => _deletionStep = null);
      _showSnack('Account deletion cancelled. Nothing more was deleted.');
    } catch (e) {
      if (mounted) setState(() => _deletionStep = null);
      _showSnack("Couldn't finish deleting your account: ${_errorText(e)}. "
          'Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authServiceProvider).currentUser;
    final themeMode = ref.watch(themeModeProvider);
    final displayName = user?.displayName;

    final list = ListView(
      children: [
        // User Info
        UserAccountsDrawerHeader(
          accountName: Text(
            (displayName == null || displayName.isEmpty) ? 'Student' : displayName,
          ),
          accountEmail: Text(user?.email ?? ''),
          currentAccountPicture: CircleAvatar(
            backgroundImage:
                user?.photoURL != null ? NetworkImage(user!.photoURL!) : null,
            child: user?.photoURL == null
                ? const Icon(Icons.person, size: 32)
                : null,
          ),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primaryContainer,
          ),
          otherAccountsPictures: [
            IconButton(
              tooltip: 'Edit name',
              onPressed: _editDisplayName,
              icon: const Icon(Icons.edit),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Theme Settings
        ListTile(
          leading: const Icon(Icons.brightness_6),
          title: const Text('App Theme'),
          trailing: DropdownButton<ThemeMode>(
            value: themeMode,
            underline: const SizedBox(),
            items: const [
              DropdownMenuItem(value: ThemeMode.system, child: Text('System')),
              DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
              DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
            ],
            onChanged: (mode) {
              if (mode != null) {
                ref.read(themeModeProvider.notifier).setTheme(mode);
              }
            },
          ),
        ),

        const Divider(),

        ListTile(
          leading: const Icon(Icons.chat_bubble_outline),
          title: const Text('Messages'),
          onTap: () => context.push('/chats'),
        ),
        ListTile(
          leading: const Icon(Icons.list_alt),
          title: const Text('My posts'),
          onTap: () => context.push('/my-posts'),
        ),
        ListTile(
          leading: const Icon(Icons.block),
          title: const Text('Blocked users'),
          onTap: () => context.push('/blocked-users'),
        ),

        const Divider(),

        ListTile(
          leading: const Icon(Icons.privacy_tip_outlined),
          title: const Text('Privacy policy'),
          trailing: const Icon(Icons.open_in_new, size: 18),
          onTap: () => _openUrl(AppConfig.privacyPolicyUrl),
        ),
        ListTile(
          leading: const Icon(Icons.description_outlined),
          title: const Text('Terms of use'),
          trailing: const Icon(Icons.open_in_new, size: 18),
          onTap: () => _openUrl(AppConfig.termsOfUseUrl),
        ),

        if (kDebugMode) ...[
          const Divider(),
          ListTile(
            leading: const Icon(Icons.cloud_upload),
            title: const Text('Seed Demo Data'),
            subtitle: const Text('Debug builds only - adds sample posts'),
            onTap: () async {
              await ref.read(dataSeederProvider).seedData();
              _showSnack('Demo data seeded!');
            },
          ),
        ],

        const Divider(),

        ListTile(
          leading: const Icon(Icons.logout, color: Colors.red),
          title: const Text('Logout', style: TextStyle(color: Colors.red)),
          onTap: () {
            ref.read(authServiceProvider).signOut();
            // Router will redirect
          },
        ),
        ListTile(
          leading: const Icon(Icons.delete_forever, color: Colors.red),
          title: const Text('Delete account',
              style: TextStyle(color: Colors.red)),
          subtitle: const Text('Permanently delete your account and posts'),
          onTap: _deletionStep == null ? _deleteAccount : null,
        ),
        const SizedBox(height: 24),
      ],
    );

    return PopScope(
      canPop: _deletionStep == null,
      child: Scaffold(
        appBar: AppBar(title: const Text('Profile & Settings')),
        body: Stack(
          children: [
            list,
            if (_deletionStep != null) ...[
              const ModalBarrier(dismissible: false, color: Colors.black54),
              Center(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        Text(_deletionStep!, textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DisplayNameDialog extends StatefulWidget {
  final String initial;
  const _DisplayNameDialog({required this.initial});

  @override
  State<_DisplayNameDialog> createState() => _DisplayNameDialogState();
}

class _DisplayNameDialogState extends State<_DisplayNameDialog> {
  static const int _maxLength = 50;
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial);
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit name'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          maxLength: _maxLength,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Display name'),
          validator: (v) {
            final t = v?.trim() ?? '';
            if (t.isEmpty) return 'Please enter a name';
            if (t.length > _maxLength) return 'Too long';
            return null;
          },
          onFieldSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

class _DeleteAccountDialog extends StatelessWidget {
  const _DeleteAccountDialog();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delete your account?'),
      content: const SingleChildScrollView(
        child: Text(
          'This permanently deletes:\n'
          '• your UniUnion account and profile\n'
          '• your LendLink listings\n'
          '• your lost & found posts and their photos\n'
          '• your empty-class posts\n'
          '• your blocked-users list\n\n'
          'Chat messages you sent are not deleted: they remain visible to the '
          'person you sent them to. Reports you filed are kept for '
          'moderation.\n\n'
          'You may be asked to sign in again to confirm. '
          'This cannot be undone.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Delete account'),
        ),
      ],
    );
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _controller = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.of(context).pop(_controller.text);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Confirm your password'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('For your security, enter your password to delete your '
              'account.'),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            obscureText: _obscure,
            decoration: InputDecoration(
              labelText: 'Password',
              suffixIcon: IconButton(
                icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Confirm')),
      ],
    );
  }
}
