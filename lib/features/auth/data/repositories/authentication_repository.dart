import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/utils/extensions/snack_bar_extension.dart';
import '../../../../core/utils/resources/supabase.dart';

abstract class AuthenticationRepository {
  Future<void> signIn({
    required String email,
    required String password,
    required BuildContext context,
  });

  Future<bool> signUp({
    required String email,
    required String password,
    required String username,
    required BuildContext context,
  });

  Future<bool> verifySignupCode({
    required String email,
    required String code,
    required BuildContext context,
  });

  Future<void> resendSignupCode({
    required String email,
    required BuildContext context,
  });

  Future<void> resetPassword({
    required String email,
    required BuildContext context,
  });
}

class AuthenticationRepositoryImpl implements AuthenticationRepository {
  static final AuthenticationRepositoryImpl _instance =
      AuthenticationRepositoryImpl._internal();

  factory AuthenticationRepositoryImpl() => _instance;

  AuthenticationRepositoryImpl._internal();

  @override
  Future<void> signIn({
    required String email,
    required String password,
    required BuildContext context,
  }) async {
    try {
      await supabase.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
    } on AuthException catch (error) {
      _showAuthError(context, error);
    } catch (error, stackTrace) {
      log('Sign-in failed', error: error, stackTrace: stackTrace);
      if (context.mounted) {
        context.showSnackBar(message: 'Unable to sign in. Please try again.');
      }
    }
  }

  @override
  Future<bool> signUp({
    required String email,
    required String password,
    required String username,
    required BuildContext context,
  }) async {
    try {
      final response = await supabase.auth.signUp(
        email: email.trim(),
        password: password,
        data: {'username': username.trim()},
      );

      if (response.user == null) {
        if (context.mounted) {
          context.showSnackBar(
            message: 'We could not complete registration. Please try again.',
          );
        }
        return false;
      }

      // A null session means Supabase is waiting for email verification.
      return response.session == null;
    } on AuthException catch (error) {
      _showAuthError(context, error);
      return false;
    } catch (error, stackTrace) {
      log('Sign-up failed', error: error, stackTrace: stackTrace);
      if (context.mounted) {
        context.showSnackBar(
          message: 'Unable to complete registration. Please try again.',
        );
      }
      return false;
    }
  }

  @override
  Future<bool> verifySignupCode({
    required String email,
    required String code,
    required BuildContext context,
  }) async {
    try {
      await supabase.auth.verifyOTP(
        email: email.trim(),
        token: code.trim(),
        type: OtpType.signup,
      );
      return true;
    } on AuthException catch (error) {
      _showAuthError(context, error);
      return false;
    } catch (error, stackTrace) {
      log('Email verification failed', error: error, stackTrace: stackTrace);
      if (context.mounted) {
        context.showSnackBar(
          message: 'Unable to verify the code. Please try again.',
        );
      }
      return false;
    }
  }

  @override
  Future<void> resendSignupCode({
    required String email,
    required BuildContext context,
  }) async {
    try {
      await supabase.auth.resend(
        type: OtpType.signup,
        email: email.trim(),
      );
      if (context.mounted) {
        context.showSnackBar(
          message: 'A new verification code has been sent.',
          background: Colors.green,
          foreground: Colors.white,
        );
      }
    } on AuthException catch (error) {
      _showAuthError(context, error);
    } catch (error, stackTrace) {
      log('Resending signup code failed',
          error: error, stackTrace: stackTrace);
      if (context.mounted) {
        context.showSnackBar(
          message: 'Unable to resend the code. Please try again later.',
        );
      }
    }
  }

  @override
  Future<void> resetPassword({
    required String email,
    required BuildContext context,
  }) async {
    try {
      await supabase.auth.resetPasswordForEmail(email.trim());
      if (context.mounted) {
        context.showSnackBar(
          message:
              'If an account exists for that email, a password reset link '
              'will be sent.',
          background: Colors.green,
          foreground: Colors.white,
        );
      }
    } on AuthException catch (error) {
      _showAuthError(context, error);
    } catch (error, stackTrace) {
      log('Password reset request failed',
          error: error, stackTrace: stackTrace);
      if (context.mounted) {
        context.showSnackBar(
          message: 'Unable to request a password reset. Please try again.',
        );
      }
    }
  }

  void _showAuthError(BuildContext context, AuthException error) {
    if (!context.mounted) return;

    final statusCode = error.statusCode;
    final message = statusCode == '429' ||
            error.message.toLowerCase().contains('rate limit') ||
            error.message.toLowerCase().contains('too many requests')
        ? 'Too many attempts. Please wait a little before trying again.'
        : 'Authentication failed. Check your details and try again.';

    context.showSnackBar(message: message);
  }
}
