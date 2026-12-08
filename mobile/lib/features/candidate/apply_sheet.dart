import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dio_client.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../core/toast.dart';
import '../../data/application_repository.dart';
import '../../data/profile_repository.dart';
import '../../models/job.dart';
import '../../providers/job_providers.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/cv_widgets.dart';
import '../../widgets/job_widgets.dart';

/// Opens the apply form: bottom sheet on mobile, dialog on tablet/desktop.
/// Returns true if the application was sent.
Future<bool> showApplySheet(BuildContext context, Job job) async {
  final result = context.isMobile
      ? await showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          backgroundColor: AppColors.surface,
          builder: (_) => _ApplyForm(job: job),
        )
      : await showDialog<bool>(
          context: context,
          builder: (_) => Dialog(
            backgroundColor: AppColors.surface,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: _ApplyForm(job: job),
            ),
          ),
        );
  return result ?? false;
}

class _ApplyForm extends ConsumerStatefulWidget {
  final Job job;
  const _ApplyForm({required this.job});

  @override
  ConsumerState<_ApplyForm> createState() => _ApplyFormState();
}

class _ApplyFormState extends ConsumerState<_ApplyForm> {
  final _coverLetter = TextEditingController();
  bool _sending = false;
  bool _uploading = false;

  @override
  void dispose() {
    _coverLetter.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    setState(() => _sending = true);
    try {
      await ref
          .read(applicationRepositoryProvider)
          .apply(widget.job.id, coverLetter: _coverLetter.text.trim());

      // Refresh "Applied" badges, applicant counts and the Applications tab
      ref.invalidate(myApplicationsProvider);
      ref.invalidate(jobSearchProvider);
      ref.invalidate(recommendationsProvider);

      navigator.pop(true);
      showToast(
        messenger,
        'Application sent to ${widget.job.company}!',
        type: ToastType.success,
      );
    } catch (e) {
      if (mounted) setState(() => _sending = false);
      showToast(messenger, apiError(e), type: ToastType.error);
    }
  }

  /// CV from the profile: it is attached automatically by the backend.
  Widget _resume() {
    final profile = ref.watch(myProfileProvider);

    if (!profile.hasValue) {
      return profile.hasError
          ? const NoCvBox(message: 'Could not load your resume.')
          : const LinearProgressIndicator();
    }

    final cv = profile.value!.cv;
    if (cv == null) {
      return NoCvBox(
        message: 'No resume. You can still apply, but adding one helps.',
        uploading: _uploading,
        onUpload: () async {
          setState(() => _uploading = true);
          await pickAndUploadCv(context, ref);
          if (mounted) setState(() => _uploading = false);
        },
      );
    }

    return CvTile(
      cv: cv,
      onView: () =>
          openCv(context, ref.read(profileRepositoryProvider).myCvLink),
    );
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        context.isMobile ? 0 : 24,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Apply to ${job.company}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                CompanyAvatar(job, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        job.remote ? '${job.location} · Remote' : job.location,
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text('Resume', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          _resume(),
          const SizedBox(height: 20),
          const Text(
            'Cover letter (optional)',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _coverLetter,
            minLines: 5,
            maxLines: 10,
            maxLength: 3000,
            decoration: const InputDecoration(
              hintText:
                  'Tell the employer why you are a great fit for this role…',
            ),
          ),
          const SizedBox(height: 4),
          const Row(
            children: [
              Icon(Icons.info_outline, size: 16, color: AppColors.subtle),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Your name, email, profile and resume will be shared '
                  'with the employer.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.subtle),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          LoadingButton(
            label: 'Submit application',
            loading: _sending,
            onPressed: _submit,
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _sending ? null : () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }
}
