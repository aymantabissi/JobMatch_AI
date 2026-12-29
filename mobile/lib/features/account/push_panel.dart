import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dio_client.dart';
import '../../core/theme.dart';
import '../../core/toast.dart';
import '../../data/push_repository.dart';

/// On / off switch for the browser notifications (Web Push).
class PushPanel extends ConsumerStatefulWidget {
  const PushPanel({super.key});

  @override
  ConsumerState<PushPanel> createState() => _PushPanelState();
}

class _PushPanelState extends ConsumerState<PushPanel> {
  PushStatus? _status; // null = loading
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    PushStatus status;
    try {
      status = await ref.read(pushRepositoryProvider).status();
    } catch (_) {
      status = PushStatus.unavailable;
    }
    if (mounted) setState(() => _status = status);
  }

  Future<void> _toggle(bool on) async {
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(pushRepositoryProvider);
    setState(() => _busy = true);
    try {
      final status = on ? await repo.enable() : await repo.disable();
      if (!mounted) return;
      setState(() => _status = status);
      if (status == PushStatus.on) {
        showToast(messenger, 'Notifications enabled on this device', type: ToastType.success);
      } else if (on) {
        showToast(messenger, 'Notifications were not allowed', type: ToastType.error);
      }
    } catch (e) {
      if (mounted) showToast(messenger, apiError(e), type: ToastType.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    if (status == null) {
      return const Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }

    final note = switch (status) {
      PushStatus.unsupported =>
        'This browser does not support notifications. On iPhone, add JobMatch to the Home Screen first.',
      PushStatus.unavailable => 'Notifications are not available on this server yet.',
      PushStatus.blocked =>
        'Notifications are blocked for this site. Allow them in your browser settings (lock icon in the address bar), then reload the page.',
      _ => null,
    };
    if (note != null) {
      return Text(note, style: const TextStyle(color: AppColors.muted, fontSize: 13));
    }

    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('Notifications on this device'),
      subtitle: const Text(
        'Application updates, new candidates, job reviews…',
        style: TextStyle(fontSize: 13),
      ),
      value: status == PushStatus.on,
      onChanged: _busy ? null : _toggle,
    );
  }
}
