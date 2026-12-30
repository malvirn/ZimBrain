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

  Future<void> signUp({
    required String email,
    required String password,
    required String username,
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
  Future<void> signUp({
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

      final user = response.user;
      if (user == null) {
        if (context.mounted) {
          context.showSnackBar(
            message: 'We could not complete registration. Please try again.',
          );
        }
        return;
      }

      // With email confirmation enabled Supabase returns a user without a
      // session. The profile must be created after confirmation/sign-in.
      if (response.session == null) {
        if (context.mounted) {
          context.showSnackBar(
            message: 'Account created. Check your email to confirm it.',
            background: Colors.green,
            foreground: Colors.white,
          );
        }
        return;
      }

      await supabase.from('users').insert({
        'user_id': user.id,
        'username': user.userMetadata?['username'] ?? username.trim(),
        'quizzes': [],
      });

      if (context.mounted) {
        context.showSnackBar(
          message: 'Your account has been created.',
          background: Colors.green,
          foreground: Colors.white,
        );
      }
    } on AuthException catch (error) {
      _showAuthError(context, error);
    } on PostgrestException catch (error, stackTrace) {
      log('Profile creation failed', error: error, stackTrace: stackTrace);
      if (context.mounted) {
        context.showSnackBar(
          message:
              'Your account was created, but its profile could not be saved. '
              'Please contact support.',
        );
      }
    } catch (error, stackTrace) {
      log('Sign-up failed', error: error, stackTrace: stackTrace);
      if (context.mounted) {
        context.showSnackBar(
          message: 'Unable to complete registration. Please try again.',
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
      log('Password reset request failed', error: error, stackTrace: stackTrace);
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
