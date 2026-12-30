import 'dart:developer';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/utils/errors/exeptions.dart';
import '../../../../core/utils/resources/supabase.dart';
import '../models/user_model.dart';

abstract class UserRemoteDataSource {
  Future<List<UserModel>> getUsers();
}

class UserRemoteDataSourceImpl implements UserRemoteDataSource {
  @override
  Future<List<UserModel>> getUsers() async {
    try {
      final response = await supabase.from('leaderboard').select();
      return response.map((user) => UserModel.fromMap(user)).toList();
    } on PostgrestException catch (error) {
      throw ServerException(message: error.message);
    } on TypeError catch (error) {
      log(error.stackTrace.toString());
      throw const ServerException(message: 'Error with getting users.');
    } catch (error, stackTrace) {
      log('Error with getting users',
          error: error, stackTrace: stackTrace);
      throw const ServerException();
    }
  }
}
