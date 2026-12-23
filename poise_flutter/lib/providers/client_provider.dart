import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poise_client/poise_client.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart';

import '../client.dart';

/// Exposes the initialized Serverpod [Client] through Riverpod.
final serverpodClientProvider = Provider<Client>((ref) => client);

/// Reactive authentication state backed by `client.auth.authInfoListenable`.
final isAuthenticatedProvider = NotifierProvider<AuthStateNotifier, bool>(
  AuthStateNotifier.new,
);

class AuthStateNotifier extends Notifier<bool> {
  @override
  bool build() {
    final c = ref.watch(serverpodClientProvider);
    void listener() {
      state = c.auth.isAuthenticated;
    }

    c.auth.authInfoListenable.addListener(listener);
    ref.onDispose(() {
      c.auth.authInfoListenable.removeListener(listener);
    });
    return c.auth.isAuthenticated;
  }

  Future<void> signOut() async {
    final c = ref.read(serverpodClientProvider);
    await c.auth.signOutDevice();
  }
}
