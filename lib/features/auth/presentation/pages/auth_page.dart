import 'package:auto_route/annotations.dart';
import 'package:auto_size_text/auto_size_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../../../../core/utils/constants/numbers.dart';
import '../../../../core/utils/extensions/snack_bar_extension.dart';
import '../../../../core/widgets/custom_elevated_button.dart';
import '../../../../core/widgets/text_field.dart';
import '../../data/repositories/authentication_repository.dart';
import '../widgets/form_column.dart';

@RoutePage()
class AuthPage extends StatefulHookWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _formKey = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) {
    final emailController = useTextEditingController();
    final passwordController = useTextEditingController();
    final usernameController = useTextEditingController();
    final codeController = useTextEditingController();
    final isSignIn = useState<bool>(true);
    final isSubmitting = useState<bool>(false);
    final isAwaitingVerification = useState<bool>(false);

    Future<void> submit() async {
      if (isSubmitting.value || !_formKey.currentState!.validate()) {
        return;
      }

      isSubmitting.value = true;
      try {
        final repository = AuthenticationRepositoryImpl();
        if (isSignIn.value) {
          await repository.signIn(
            email: emailController.text,
            password: passwordController.text,
            context: context,
          );
        } else {
          final requiresVerification = await repository.signUp(
            email: emailController.text,
            password: passwordController.text,
            username: usernameController.text,
            context: context,
          );

          if (mounted && requiresVerification) {
            codeController.clear();
            isAwaitingVerification.value = true;
            context.showSnackBar(
              message: 'Enter the six-digit code sent to your email.',
              background: Colors.green,
              foreground: Colors.white,
            );
          }
        }
      } finally {
        if (mounted) isSubmitting.value = false;
      }
    }

    Future<void> verifyCode() async {
      if (isSubmitting.value) return;
      final code = codeController.text.trim();
      if (!RegExp(r'^\d{6}$').hasMatch(code)) {
        context.showSnackBar(message: 'Enter the six-digit verification code.');
        return;
      }

      isSubmitting.value = true;
      try {
        await AuthenticationRepositoryImpl().verifySignupCode(
          email: emailController.text,
          code: code,
          context: context,
        );
      } finally {
        if (mounted) isSubmitting.value = false;
      }
    }

    Future<void> resendCode() async {
      if (isSubmitting.value) return;
      isSubmitting.value = true;
      try {
        await AuthenticationRepositoryImpl().resendSignupCode(
          email: emailController.text,
          context: context,
        );
      } finally {
        if (mounted) isSubmitting.value = false;
      }
    }

    Future<void> requestPasswordReset() async {
      final email = emailController.text.trim();
      final isValidEmail =
          RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email);

      if (!isValidEmail) {
        context.showSnackBar(message: 'Enter a valid email address first.');
        return;
      }

      if (isSubmitting.value) return;

      isSubmitting.value = true;
      try {
        await AuthenticationRepositoryImpl().resetPassword(
          email: email,
          context: context,
        );
      } finally {
        if (mounted) isSubmitting.value = false;
      }
    }

    final title = isAwaitingVerification.value
        ? 'Verify your email'
        : isSignIn.value
            ? 'Sign In'
            : 'Sign Up';

    return Scaffold(
      body: FormColumn(
        formKey: _formKey,
        children: [
          SizedBox(
            width: MediaQuery.sizeOf(context).width * 0.55,
            height: 200,
            child: AutoSizeText(
              title,
              maxLines: 1,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10000,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (isAwaitingVerification.value) ...[
            Text(
              'We sent a six-digit verification code to '
              '${emailController.text.trim()}. Enter it below to activate '
              'your ZimBrain account.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: kHugePadding),
            TextFormField(
              controller: codeController,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 6,
              autofocus: true,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: const InputDecoration(
                labelText: '6-digit verification code',
                hintText: '000000',
                counterText: '',
              ),
              validator: (value) {
                if (value == null || !RegExp(r'^\d{6}$').hasMatch(value)) {
                  return 'Enter all six digits';
                }
                return null;
              },
            ),
            const SizedBox(height: kHugePadding),
            AbsorbPointer(
              absorbing: isSubmitting.value,
              child: CustomElevatedButton(
                onPressed: verifyCode,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (isSubmitting.value) ...[
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: kDefaultPadding),
                    ],
                    Text(isSubmitting.value ? 'Please wait...' : 'Verify email'),
                  ],
                ),
              ),
            ),
            TextButton(
              onPressed: isSubmitting.value ? null : resendCode,
              child: const Text('Resend code'),
            ),
            TextButton(
              onPressed: isSubmitting.value
                  ? null
                  : () {
                      isAwaitingVerification.value = false;
                      codeController.clear();
                    },
              child: const Text('Back to sign up'),
            ),
          ] else ...[
            SupaTextField(
              label: 'Email',
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              isEmptyError: 'Please enter an email',
              validator: (value) {
                final email = value?.trim() ?? '';
                if (email.isEmpty) return 'Please enter an email';
                if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                    .hasMatch(email)) {
                  return 'Please enter a valid email address';
                }
                return null;
              },
            ),
            const SizedBox(height: kDefaultPadding),
            SupaTextField(
              label: 'Password',
              controller: passwordController,
              keyboardType: TextInputType.visiblePassword,
              isEmptyError: 'Please enter a password',
            ),
            if (!isSignIn.value) ...[
              const SizedBox(height: kDefaultPadding),
              SupaTextField(
                label: 'Username',
                controller: usernameController,
                keyboardType: TextInputType.name,
                isEmptyError: 'Please enter a username',
              ),
            ],
            if (isSignIn.value)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: isSubmitting.value ? null : requestPasswordReset,
                  child: const Text('Forgot password?'),
                ),
              ),
            const SizedBox(height: kHugePadding),
            AbsorbPointer(
              absorbing: isSubmitting.value,
              child: CustomElevatedButton(
                onPressed: submit,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (isSubmitting.value) ...[
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: kDefaultPadding),
                    ],
                    Text(
                      isSubmitting.value
                          ? 'Please wait...'
                          : isSignIn.value
                              ? 'Sign In'
                              : 'Sign Up',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: kHugePadding),
            TextButton(
              onPressed: isSubmitting.value
                  ? null
                  : () => isSignIn.value = !isSignIn.value,
              child: Text(
                isSignIn.value ? 'Sign up instead' : 'Sign in instead',
              ),
            ),
          ],
        ],
      ),
    );
  }
}
