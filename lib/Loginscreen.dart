import 'package:flutter/material.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/HomeScreen.dart' show UniklLogo;
import 'package:fyp1/RegisterScreen.dart';
import 'package:fyp1/AuthService.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Opens the reset sheet, pre-filled with whatever is in the email field.
  Future<void> _openPasswordReset() async {
    final sentTo = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          _PasswordResetSheet(initialEmail: _emailController.text.trim()),
    );
    if (sentTo == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'If an account exists for $sentTo, a reset link is on its way. '
          'Check your inbox and spam folder.',
        ),
        duration: const Duration(seconds: 6),
      ),
    );
  }

  void _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final error = await AuthService.login(
      _emailController.text.trim(),
      _passwordController.text,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (error != null) {
      final scheme = Theme.of(context).colorScheme;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error,
            style: TextStyle(color: scheme.onErrorContainer),
          ),
          backgroundColor: scheme.errorContainer,
        ),
      );
    }
    // On success AuthWrapper sees the new auth state and opens the app.
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    // ---- Logo size: change this one number, the layout follows ----
    const logoWidth = 240.0;
    // ----------------------------------------------------------------

    return AnnotatedRegion(
      value: AppTheme.overlayOn(scheme.primary),
      child: Scaffold(
        backgroundColor: scheme.primary,
        body: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              // The sheet stretches to the bottom on tall phones and the page
              // scrolls on short ones.
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  children: [
                    // 1. Brand header
                    AuthHeader(
                      child: Column(
                        children: [
                          const UniklLogo(
                            width: logoWidth,
                            radius: AppTheme.cornerExtraLarge,
                            padding: EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 18,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'MIITMesh',
                            textAlign: TextAlign.center,
                            style: text.headlineMedium!.copyWith(
                              color: scheme.onPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'UniKL MIIT peer learning & mentorship',
                            textAlign: TextAlign.center,
                            style: text.titleMedium!.copyWith(
                              color: scheme.onPrimary.withAlpha(210),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 2. Form sheet
                    Expanded(
                      child: AuthSheet(
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text('Welcome back', style: text.displaySmall),
                              const SizedBox(height: 6),
                              Text(
                                'Log in to keep learning with your peers',
                                style: text.bodyLarge!.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),

                              const SizedBox(height: 28),

                              TextFormField(
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.email],
                                decoration: const InputDecoration(
                                  labelText: 'Email address',
                                  hintText: 'student@unikl.edu.my',
                                  prefixIcon: Icon(
                                    Icons.alternate_email_rounded,
                                  ),
                                ),
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) {
                                    return 'Please enter your email';
                                  }
                                  final emailRegex = RegExp(
                                    r'^[\w-.]+@([\w-]+\.)+[\w-]{2,}$',
                                  );
                                  if (!emailRegex.hasMatch(v.trim())) {
                                    return 'Enter a valid email';
                                  }
                                  return null;
                                },
                              ),

                              const SizedBox(height: 16),

                              TextFormField(
                                controller: _passwordController,
                                obscureText: _obscurePassword,
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.password],
                                onFieldSubmitted: (_) {
                                  if (!_isLoading) _login();
                                },
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  prefixIcon: const Icon(
                                    Icons.lock_outline_rounded,
                                  ),
                                  suffixIcon: Padding(
                                    padding: const EdgeInsets.only(right: 4),
                                    child: IconButton(
                                      tooltip: _obscurePassword
                                          ? 'Show password'
                                          : 'Hide password',
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                      onPressed: () => setState(
                                        () => _obscurePassword =
                                            !_obscurePassword,
                                      ),
                                    ),
                                  ),
                                ),
                                validator: (v) {
                                  if (v == null || v.isEmpty) {
                                    return 'Please enter your password';
                                  }
                                  if (v.length < 8) {
                                    return 'Password must be at least 8 characters';
                                  }
                                  return null;
                                },
                              ),

                              const SizedBox(height: 4),

                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: _openPasswordReset,
                                  child: const Text('Forgot password?'),
                                ),
                              ),

                              const SizedBox(height: 16),

                              FilledButton(
                                onPressed: _isLoading ? null : _login,
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(60),
                                ),
                                child: _isLoading
                                    ? SizedBox.square(
                                        dimension: 24,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 3,
                                          color: scheme.onSurface,
                                        ),
                                      )
                                    : const Text('Log in'),
                              ),

                              const SizedBox(height: 12),

                              OutlinedButton(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const RegisterScreen(),
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(60),
                                ),
                                child: const Text('Create an account'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Brand-coloured top area shared by Login and Register.
class AuthHeader extends StatelessWidget {
  final Widget child;
  const AuthHeader({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned(
          top: -40,
          right: -40,
          child: ShapeBox(
            shape: ExpressiveShapes.sunny,
            color: scheme.onPrimary.withAlpha(20),
            size: 200,
          ),
        ),
        Positioned(
          bottom: 24,
          left: -24,
          child: ShapeBox(
            shape: ExpressiveShapes.clover,
            color: scheme.onPrimary.withAlpha(16),
            size: 110,
          ),
        ),
        SafeArea(
          bottom: false,
          child: SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
              child: child,
            ),
          ),
        ),
      ],
    );
  }
}

/// Surface sheet with large top corners that holds the form.
class AuthSheet extends StatelessWidget {
  final Widget child;
  const AuthSheet({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppTheme.cornerExtraExtraLarge),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        24,
        36,
        24,
        24 + MediaQuery.of(context).padding.bottom,
      ),
      child: child,
    );
  }
}

/// Bottom sheet that asks for an email and sends Firebase's reset link.
/// Pops with the email address on success.
class _PasswordResetSheet extends StatefulWidget {
  final String initialEmail;
  const _PasswordResetSheet({required this.initialEmail});

  @override
  State<_PasswordResetSheet> createState() => _PasswordResetSheetState();
}

class _PasswordResetSheetState extends State<_PasswordResetSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _emailController = TextEditingController(
    text: widget.initialEmail,
  );
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;
    final email = _emailController.text.trim();

    setState(() {
      _sending = true;
      _error = null;
    });

    final error = await AuthService.sendPasswordReset(email);

    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, email);
    } else {
      setState(() {
        _sending = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Padding(
      // Keeps the sheet above the keyboard.
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: ShapeBox(
                    shape: ExpressiveShapes.cookie,
                    color: scheme.primaryContainer,
                    size: 56,
                    child: Icon(
                      Icons.lock_reset_rounded,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Reset your password', style: text.headlineSmall),
                const SizedBox(height: 6),
                Text(
                  "Enter your account email and we'll send you a link to "
                  'choose a new password.',
                  style: text.bodyLarge!.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _emailController,
                  autofocus: widget.initialEmail.isEmpty,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.send,
                  autofillHints: const [AutofillHints.email],
                  onFieldSubmitted: (_) {
                    if (!_sending) _send();
                  },
                  decoration: InputDecoration(
                    labelText: 'Email address',
                    hintText: 'student@unikl.edu.my',
                    prefixIcon: const Icon(Icons.alternate_email_rounded),
                    errorText: _error,
                    errorMaxLines: 3,
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Please enter your email';
                    }
                    final emailRegex = RegExp(
                      r'^[\w-.]+@([\w-]+\.)+[\w-]{2,}$',
                    );
                    if (!emailRegex.hasMatch(v.trim())) {
                      return 'Enter a valid email';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _sending ? null : _send,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                  ),
                  child: _sending
                      ? SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: scheme.onSurface,
                          ),
                        )
                      : const Text('Send reset link'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
