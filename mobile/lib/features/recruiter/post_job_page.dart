import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dio_client.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../core/toast.dart';
import '../../data/job_repository.dart';
import '../../models/job.dart';
import '../../providers/job_providers.dart';
import '../../widgets/app_text_field.dart';

/// Recruiter: form to publish a new job.
class PostJobPage extends ConsumerStatefulWidget {
  const PostJobPage({super.key});

  @override
  ConsumerState<PostJobPage> createState() => _PostJobPageState();
}

class _PostJobPageState extends ConsumerState<PostJobPage> {
  final _formKey = GlobalKey<FormState>();

  final _title = TextEditingController();
  final _location = TextEditingController();
  final _salary = TextEditingController();
  final _description = TextEditingController();
  final _requirements = TextEditingController();
  final _skills = TextEditingController();

  String _type = Job.types.first;
  bool _remote = false;
  bool _sending = false;

  @override
  void dispose() {
    for (final c in [
      _title,
      _location,
      _salary,
      _description,
      _requirements,
      _skills,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? value, String message) =>
      value == null || value.trim().isEmpty ? message : null;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    setState(() => _sending = true);

    try {
      await ref.read(jobRepositoryProvider).create(
            title: _title.text.trim(),
            location: _location.text.trim(),
            description: _description.text.trim(),
            type: _type,
            remote: _remote,
            salary: _salary.text.trim(),
            // One requirement per line
            requirements: _requirements.text
                .split('\n')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toList(),
            // Comma separated
            skills: _skills.text
                .split(',')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toList(),
          );

      ref.invalidate(myJobsProvider);
      showToast(messenger, 'Job published!', type: ToastType.success);
      router.go('/recruiter');
    } catch (e) {
      if (mounted) setState(() => _sending = false);
      showToast(messenger, apiError(e), type: ToastType.error);
    }
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
      );

  @override
  Widget build(BuildContext context) {
    final form = Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: 'Job title',
            hint: 'e.g. Flutter Developer',
            controller: _title,
            textInputAction: TextInputAction.next,
            validator: (v) => _required(v, 'Le titre est obligatoire'),
          ),
          const SizedBox(height: 18),
          AppTextField(
            label: 'Location',
            hint: 'e.g. Casablanca',
            icon: Icons.place_outlined,
            controller: _location,
            textInputAction: TextInputAction.next,
            validator: (v) => _required(v, 'La localisation est obligatoire'),
          ),
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Remote possible'),
            value: _remote,
            onChanged: (v) => setState(() => _remote = v),
          ),
          const SizedBox(height: 6),
          _label('Job type'),
          DropdownButtonFormField<String>(
            initialValue: _type,
            items: [
              for (final t in Job.types)
                DropdownMenuItem(value: t, child: Text(t)),
            ],
            onChanged: (v) => setState(() => _type = v ?? _type),
          ),
          const SizedBox(height: 18),
          AppTextField(
            label: 'Salary (optional)',
            hint: 'e.g. 12 000 – 16 000 MAD / month',
            icon: Icons.payments_outlined,
            controller: _salary,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 18),
          _label('Description'),
          TextFormField(
            controller: _description,
            minLines: 5,
            maxLines: 12,
            decoration: const InputDecoration(
              hintText: 'What will the person do? Team, missions, benefits…',
            ),
            validator: (v) => _required(v, 'La description est obligatoire'),
          ),
          const SizedBox(height: 18),
          _label('Requirements (one per line)'),
          TextFormField(
            controller: _requirements,
            minLines: 3,
            maxLines: 8,
            decoration: const InputDecoration(
              hintText: '2+ years with Flutter\nREST APIs\nGit',
            ),
          ),
          const SizedBox(height: 18),
          AppTextField(
            label: 'Skills (comma separated)',
            hint: 'Flutter, Dart, Riverpod',
            controller: _skills,
          ),
          const SizedBox(height: 28),
          LoadingButton(
            label: 'Publish job',
            loading: _sending,
            onPressed: _submit,
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Post a job')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: MaxWidthBox(
          maxWidth: 720,
          child: context.isMobile
              ? form
              : Card(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Job details',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Candidates will see this information on the job '
                          'page.',
                          style: TextStyle(color: AppColors.muted),
                        ),
                        const SizedBox(height: 28),
                        form,
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
