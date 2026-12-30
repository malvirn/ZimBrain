import 'package:auto_route/annotations.dart';
import 'package:auto_size_text/auto_size_text.dart';
import 'package:flutter/material.dart';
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
    final isSignIn = useState<bool>(true);
    final isSubmitting = useState<bool>(false);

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
          await repository.signUp(
            email: emailController.text,
            password: passwordController.text,
            username: usernameController.text,
            context: context,
          );
        }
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

    return Scaffold(
      body: FormColumn(
        formKey: _formKey,
        children: [
          SizedBox(
            width: MediaQuery.sizeOf(context).width * 0.55,
            height: 200,
            child: AutoSizeText(
              isSignIn.value ? 'Sign In' : 'Sign Up',
              maxLines: 1,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10000,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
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
      ),
    );
  }
}
