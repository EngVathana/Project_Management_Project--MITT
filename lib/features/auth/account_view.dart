import 'dart:convert';

import 'package:flutter/material.dart';

import '../../app/widgets.dart';
import '../../core/api_client.dart';
import 'session.dart';

String? validatePhone(String? input) {
  final value = input?.trim() ?? '';
  final count = value.replaceAll(RegExp(r'\D'), '').length;
  return !RegExp(r'^\+?[\d() .-]+$').hasMatch(value) || count < 7 || count > 15
      ? 'Enter a valid phone number.'
      : null;
}

String? validatePassword(String? value) =>
    value == null || value.length < 8 || utf8.encode(value).length > 72
    ? 'Use 8 characters or more, up to 72 UTF-8 bytes.'
    : null;

class AccountView extends StatefulWidget {
  const AccountView({super.key, required this.session});
  final Session session;
  @override
  State<AccountView> createState() => _AccountViewState();
}

class _AccountViewState extends State<AccountView> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final phone = TextEditingController();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  bool creating = false;
  String? error;
  bool busy = false;

  @override
  void dispose() {
    for (final controller in [name, phone, password, confirmation]) {
      controller.dispose();
    }
    super.dispose();
  }

  void select({required bool create}) {
    final enteredPhone = phone.text;
    form.currentState!.reset();
    phone.text = enteredPhone;
    password.clear();
    confirmation.clear();
    setState(() {
      creating = create;
      error = null;
    });
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    final session = widget.session;
    try {
      if (creating) {
        await session.repository.register(
          name.text,
          phone.text,
          password.text,
          confirmation.text,
          portal: session.portal,
        );
        if (mounted) {
          select(create: false);
          notify(context, 'Account created. Sign in to continue.');
        }
      } else {
        await session.login(phone.text, password.text);
      }
    } on ApiFailure catch (failure) {
      if (mounted) setState(() => error = failure.message);
    } on Exception {
      if (mounted) setState(() => error = 'Could not complete account access.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageList(
      width: 432,
      children: [
        SizedBox(
          height: 144,
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Positioned(
                left: 22,
                top: 24,
                child: Icon(Icons.pets, color: Color(0xffdfd4eb)),
              ),
              const Positioned(
                right: 25,
                bottom: 24,
                child: Icon(Icons.pets, color: Color(0xffdfd4eb)),
              ),
              Image.asset('assets/mitt.png', width: 150),
            ],
          ),
        ),
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Form(
              key: form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionTitle(
                    creating ? 'Create your account' : 'Sign in to MITT',
                  ),
                  if (widget.session.signedOutNotice case final String notice
                      when !creating)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Semantics(liveRegion: true, child: Text(notice)),
                    ),
                  if (creating)
                    InputField(
                      label: 'Full name',
                      controller: name,
                      validator: (value) =>
                          (value?.trim().length ?? 0) < 1 ||
                              value!.trim().length > 100
                          ? 'Enter up to 100 characters.'
                          : null,
                    ),
                  InputField(
                    label: 'Phone number',
                    controller: phone,
                    keyboard: TextInputType.phone,
                    validator: validatePhone,
                  ),
                  SecretField(
                    label: 'Password',
                    controller: password,
                    validator: validatePassword,
                  ),
                  if (creating)
                    SecretField(
                      label: 'Confirm password',
                      controller: confirmation,
                      validator: (value) => value != password.text
                          ? 'The passwords do not match.'
                          : null,
                    ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ),
                  FilledButton(
                    onPressed: busy ? null : submit,
                    child: Text(
                      busy
                          ? 'Please wait…'
                          : (creating ? 'Create account' : 'Sign in'),
                    ),
                  ),
                  TextButton(
                    onPressed: busy ? null : () => select(create: !creating),
                    child: Text(
                      !creating
                          ? (widget.session.portal
                                ? 'Register as a store owner'
                                : 'New to MITT? Sign up')
                          : 'Back to sign in',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class ProfileView extends StatefulWidget {
  const ProfileView({super.key, required this.session});

  final Session session;

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  final form = GlobalKey<FormState>();
  final current = TextEditingController();
  final next = TextEditingController();
  final confirmation = TextEditingController();
  bool changingPassword = false;
  bool busy = false;
  String? error;

  @override
  void dispose() {
    for (final controller in [current, next, confirmation]) {
      controller.dispose();
    }
    super.dispose();
  }

  void cancelPasswordChange() {
    current.clear();
    next.clear();
    confirmation.clear();
    setState(() {
      changingPassword = false;
      error = null;
    });
  }

  Future<void> submitPassword() async {
    if (!form.currentState!.validate()) return;
    await run(
      () => widget.session.changePassword(
        current.text,
        next.text,
        confirmation.text,
      ),
    );
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } on ApiFailure catch (failure) {
      if (mounted) setState(() => error = failure.message);
    } on Exception {
      if (mounted) {
        setState(() => error = 'Could not complete the account action.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.session.user!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final role = switch (user['role']) {
      'admin' => 'Administrator',
      'store_owner' => 'Store owner',
      _ => 'Pet owner',
    };

    return PageList(
      width: 540,
      children: [
        const SectionTitle('Account'),
        Card(
          color: colors.primaryContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 27,
                  backgroundColor: colors.primary,
                  foregroundColor: colors.onPrimary,
                  child: const Icon(Icons.person_outline, size: 29),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user['name'] as String,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: colors.onPrimaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        role,
                        style: TextStyle(color: colors.onPrimaryContainer),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.phone_outlined),
            title: const Text('Phone number'),
            subtitle: Text(user['phone'] as String),
          ),
        ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                leading: const Icon(Icons.lock_outline),
                title: const Text('Change password'),
                trailing: Icon(
                  changingPassword ? Icons.expand_less : Icons.expand_more,
                ),
                onTap: busy
                    ? null
                    : changingPassword
                    ? cancelPasswordChange
                    : () => setState(() => changingPassword = true),
              ),
              if (changingPassword)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  child: Form(
                    key: form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SecretField(
                          label: 'Current password',
                          controller: current,
                          validator: validatePassword,
                        ),
                        SecretField(
                          label: 'New password',
                          controller: next,
                          validator: (value) =>
                              validatePassword(value) ??
                              (value == current.text
                                  ? 'Choose a different password.'
                                  : null),
                        ),
                        SecretField(
                          label: 'Confirm new password',
                          controller: confirmation,
                          validator: (value) => value == next.text
                              ? null
                              : 'The passwords do not match.',
                        ),
                        const Text(
                          'You’ll sign in again after changing your password.',
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: busy ? null : submitPassword,
                          child: const Text('Save new password'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(error!, style: TextStyle(color: colors.error)),
            ),
          ),
        if (busy) const LinearProgressIndicator(),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: busy ? null : () => run(widget.session.logout),
          icon: const Icon(Icons.logout),
          label: const Text('Sign out'),
        ),
      ],
    );
  }
}

class SecretField extends StatefulWidget {
  const SecretField({
    super.key,
    required this.label,
    required this.controller,
    required this.validator,
  });
  final String label;
  final TextEditingController controller;
  final FormFieldValidator<String> validator;
  @override
  State<SecretField> createState() => _SecretFieldState();
}

class _SecretFieldState extends State<SecretField> {
  bool hidden = true;
  @override
  Widget build(BuildContext context) => InputField(
    label: widget.label,
    controller: widget.controller,
    validator: widget.validator,
    obscure: hidden,
    suffix: IconButton(
      tooltip: hidden ? 'Show password' : 'Hide password',
      onPressed: () => setState(() => hidden = !hidden),
      icon: Icon(
        hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
      ),
    ),
  );
}
