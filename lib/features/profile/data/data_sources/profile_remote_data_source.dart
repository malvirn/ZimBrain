import 'dart:developer';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/utils/errors/exeptions.dart';
import '../../../../core/utils/resources/supabase.dart';

abstract class ProfileRemoteDataSource {
  Future<void> updateProfile({required String username});
}

class ProfileRemoteDataSourceImpl implements ProfileRemoteDataSource {
  @override
  Future<void> updateProfile({required String username}) async {
    final normalizedUsername = username.trim();
    if (normalizedUsername.isEmpty || normalizedUsername.length > 32) {
      throw const ServerException(
        message: 'Username must be between 1 and 32 characters.',
      );
    }

    try {
      // A database trigger mirrors this Auth metadata change into the private
      // profile row. The client never writes directly to protected profile data.
      await supabase.auth.updateUser(
        UserAttributes(data: {'username': normalizedUsername}),
      );
    } on AuthException catch (error) {
      throw ServerException(message: error.message);
    } catch (error, stackTrace) {
      log('Error with updating profile',
          error: error, stackTrace: stackTrace);
      throw const ServerException();
    }
  }
}
