
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme.dart';
import 'data/push_repository.dart';
import 'providers/auth_provider.dart';
import 'router/router.dart';

void main() {
  runApp(
    const ProviderScope(
      child: MyApp(),
    ),
  );
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    // Signed in (and email verified): re-link this browser's push
    // subscription to the user, if notifications were switched on.
    ref.listen(
      authProvider.select((s) => (s.user?.id, s.user?.emailVerified)),
      (_, next) {
        if (next.$1 != null && next.$2 == true) {
          ref.read(pushRepositoryProvider).resync();
        }
      },
    );

    return MaterialApp.router(
      title: 'JobMatch AI',

      debugShowCheckedModeBanner: false,

      theme: AppTheme.light,

      routerConfig: router,
    );
  }
}
