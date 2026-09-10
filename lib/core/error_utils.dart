import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:io';

class ErrorUtils {
  static String getFriendlyAuthErrorMessage(dynamic error) {
    if (error is AuthException) {
      final message = error.message.toLowerCase();
      
      if (message.contains('invalid login credentials')) {
        return 'The email or password you entered is incorrect. Please try again.';
      }
      if (message.contains('user already exists')) {
        return 'An account with this email already exists. Try signing in instead.';
      }
      if (message.contains('email not confirmed')) {
        return 'Please confirm your email address before signing in.';
      }
      if (message.contains('network error') || message.contains('failed host lookup')) {
        return 'We\'re having trouble connecting to the server. Please check your internet connection.';
      }
      if (message.contains('too many requests')) {
        return 'Too many attempts. Please wait a few minutes and try again.';
      }
      
      return error.message; // Fallback to original if we don't have a specific map
    }

    if (error is SocketException) {
      return 'Internet connection lost. Please check your Wi-Fi or mobile data.';
    }

    return 'Something went wrong. Please try again later.';
  }

  static String getFriendlyNetworkErrorMessage(String? error) {
    if (error == null) return 'No network detected.';
    
    final e = error.toLowerCase();
    if (e.contains('no network')) {
      return 'You\'re not connected to Wi-Fi. SecureNet needs a local network connection to perform audits.';
    }
    if (e.contains('permission')) {
      return 'Location permissions are needed to identify your Wi-Fi network name.';
    }
    
    return error;
  }
}
