import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dio_client.dart';
import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../core/toast.dart';
import '../../data/profile_repository.dart';
import '../../models/candidate_profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/job_providers.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/application_widgets.dart';
import '../../widgets/cv_widgets.dart';
import 'candidate_nav.dart';
import 'cv_import_dialog.dart';

/// Candidate: edit profile (headline, skills, experience, education) + CV.
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myProfileProvider);

    final Widget body;
    if (async.hasError && !async.hasValue) {
      body = Padding(
        padding: const EdgeInsets.all(24),
        child: MessageBlock(
          icon: Icons.cloud_off_outlined,
          title: 'Could not load your profile',
          message: apiError(async.error!),
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(myProfileProvider),
        ),
      );
    } else if (!async.hasValue) {
      body = const LoadingBlock();
    } else {
      // The form is created once with the loaded data; refreshes (after a
      // CV upload) keep the value, so unsaved edits are not lost.
      body = _ProfileForm(initial: async.value!);
    }

    return AppShell(
      selectedIndex: CandidateTab.profile,
      destinations: candidateDestinations,
      onNavigate: onCandidateNavigate,
      body: body,
    );
  }
}

class _ProfileForm extends ConsumerStatefulWidget {
  final CandidateProfile initial;
  const _ProfileForm({required this.initial});

  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  late final _headline = TextEditingController(text: widget.initial.headline);
  late final _location = TextEditingController(text: widget.initial.location);
  late final _phone = TextEditingController(text: widget.initial.phone);
  late final _about = TextEditingController(text: widget.initial.about);
  final _skillInput = TextEditingController();

  late List<String> _skills = List.of(widget.initial.skills);
  late List<Experience> _experience = List.of(widget.initial.experience);
  late List<Education> _education = List.of(widget.initial.education);

  bool _saving = false;
  bool _uploading = false;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    // Keep the "profile strength" meter live while typing
    for (final c in [_headline, _location]) {
      c.addListener(_refresh);
    }
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    for (final c in [_headline, _location, _phone, _about, _skillInput]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Current form values (+ CV from the server) — used for the strength meter.
  CandidateProfile _current(CvInfo? cv) => CandidateProfile(
        headline: _headline.text.trim(),
        location: _location.text.trim(),
        phone: _phone.text.trim(),
        about: _about.text.trim(),
        skills: _skills,
        experience: _experience,
        education: _education,
        cv: cv,
      );

  void _addSkill() {
    final value = _skillInput.text.trim();
    if (value.isEmpty) return;
    final exists = _skills.any((s) => s.toLowerCase() == value.toLowerCase());
    setState(() {
      if (!exists && _skills.length < 50) _skills = [..._skills, value];
      _skillInput.clear();
    });
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      final saved =
          await ref.read(profileRepositoryProvider).save(_current(null));
      ref.invalidate(myProfileProvider);
      // New skills -> new match scores on the job list
      ref.invalidate(jobSearchProvider);
      ref.invalidate(recommendationsProvider);
      setState(() {
        _skills = List.of(saved.skills); // server cleans duplicates
        _experience = List.of(saved.experience);
        _education = List.of(saved.education);
      });
      showToast(messenger, 'Profile saved', type: ToastType.success);
    } catch (e) {
      showToast(messenger, apiError(e), type: ToastType.error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _upload() async {
    setState(() => _uploading = true);
    final uploaded = await pickAndUploadCv(context, ref);
    if (!mounted) return;
    setState(() => _uploading = false);

    // Right after a new CV: propose to fill the profile with it
    if (uploaded) await _importFromCv();
  }

  /// Reads the CV with the ai-service, lets the candidate choose what to
  /// keep, then fills the form (the candidate still has to press Save).
  Future<void> _importFromCv() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _importing = true);

    CandidateProfile found;
    try {
      found = await ref.read(profileRepositoryProvider).parseCv();
    } catch (e) {
      showToast(messenger, apiError(e), type: ToastType.error);
      if (mounted) setState(() => _importing = false);
      return;
    }
    if (!mounted) return;
    setState(() => _importing = false);

    final selection = await showCvImportDialog(
      context,
      found: found,
      current: _current(null),
    );
    if (selection == null || !mounted) return;

    setState(() {
      if (selection.headline != null) _headline.text = selection.headline!;
      if (selection.location != null) _location.text = selection.location!;
      if (selection.phone != null) _phone.text = selection.phone!;
      if (selection.about != null) _about.text = selection.about!;

      final known = _skills.map((s) => s.toLowerCase()).toSet();
      _skills = [
        ..._skills,
        ...selection.skills.where((s) => known.add(s.toLowerCase())),
      ].take(50).toList();

      final knownExp = _experience.map(experienceKey).toSet();
      _experience = [
        ..._experience,
        ...selection.experience.where((e) => knownExp.add(experienceKey(e))),
      ];

      final knownEdu = _education.map(educationKey).toSet();
      _education = [
        ..._education,
        ...selection.education.where((e) => knownEdu.add(educationKey(e))),
      ];
    });

    showToast(
      messenger,
      '${selection.count} items added — check them, then press "Save profile"',
      type: ToastType.success,
    );
  }

  Future<void> _deleteCv() async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete resume?'),
        content: const Text(
          'Applications you already sent keep the resume they were sent with.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref.read(profileRepositoryProvider).deleteCv();
      ref.invalidate(myProfileProvider);
      showToast(messenger, 'Resume deleted', type: ToastType.info);
    } catch (e) {
      showToast(messenger, apiError(e), type: ToastType.error);
    }
  }

  // ---------- Experience / education dialogs ----------

  Future<void> _editExperience([int? index]) async {
    final e = index == null ? null : _experience[index];
    final result = await _showEntryDialog(
      context,
      title: index == null ? 'Add experience' : 'Edit experience',
      fields: [
        ('Job title', e?.title ?? '', true, 1),
        ('Company', e?.company ?? '', false, 1),
        ('Period (e.g. 2023 – Present)', e?.period ?? '', false, 1),
        ('Description', e?.description ?? '', false, 4),
      ],
    );
    if (result == null) return;
    final item = Experience(
      title: result[0],
      company: result[1],
      period: result[2],
      description: result[3],
    );
    setState(() {
      _experience = [..._experience];
      index == null ? _experience.add(item) : _experience[index] = item;
    });
  }

  Future<void> _editEducation([int? index]) async {
    final e = index == null ? null : _education[index];
    final result = await _showEntryDialog(
      context,
      title: index == null ? 'Add education' : 'Edit education',
      fields: [
        ('School / University', e?.school ?? '', true, 1),
        ('Degree', e?.degree ?? '', false, 1),
        ('Period (e.g. 2018 – 2023)', e?.period ?? '', false, 1),
      ],
    );
    if (result == null) return;
    final item =
        Education(school: result[0], degree: result[1], period: result[2]);
    setState(() {
      _education = [..._education];
      index == null ? _education.add(item) : _education[index] = item;
    });
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider.select((s) => s.user));
    final cv = ref.watch(myProfileProvider).value?.cv;
    final current = _current(cv);
    final desktop = context.isDesktop;

    final resumeCard = _Section(
      title: 'Resume',
      subtitle: 'PDF, 5 MB max. Sent automatically when you apply.',
      child: cv == null
          ? NoCvBox(
              message: 'No resume yet. Employers like to see one.',
              onUpload: _upload,
              uploading: _uploading,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CvTile(
                  cv: cv,
                  onView: () => openCv(
                    context,
                    ref.read(profileRepositoryProvider).myCvLink,
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'Delete resume',
                      onPressed: _deleteCv,
                      icon: const Icon(Icons.delete_outline,
                          size: 20, color: AppColors.danger),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: _importing || _uploading ? null : _importFromCv,
                  icon: _importing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.auto_awesome, size: 20),
                  label: Text(
                    _importing ? 'Reading your CV…' : 'Fill profile from CV',
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _uploading || _importing ? null : _upload,
                  icon: const Icon(Icons.upload_file, size: 20),
                  label: Text(_uploading ? 'Uploading…' : 'Replace resume'),
                ),
              ],
            ),
    );

    final strengthCard = _StrengthCard(profile: current);

    final basics = _Section(
      title: 'About you',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Name / email come from the account
          Text(
            user?.fullName ?? '',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(user?.email ?? '',
              style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 18),
          AppTextField(
            label: 'Headline',
            hint: 'e.g. Flutter Developer',
            controller: _headline,
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, c) {
              final location = AppTextField(
                label: 'Location',
                hint: 'e.g. Casablanca',
                icon: Icons.place_outlined,
                controller: _location,
              );
              final phone = AppTextField(
                label: 'Phone',
                hint: '06 00 00 00 00',
                icon: Icons.phone_outlined,
                controller: _phone,
                keyboardType: TextInputType.phone,
              );
              if (c.maxWidth < 480) {
                return Column(
                  children: [location, const SizedBox(height: 16), phone],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: location),
                  const SizedBox(width: 16),
                  Expanded(child: phone),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          const Text('Summary',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          TextField(
            controller: _about,
            minLines: 3,
            maxLines: 8,
            maxLength: 2000,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'A few lines about your experience and what you want.',
            ),
          ),
        ],
      ),
    );

    final skills = _Section(
      title: 'Skills',
      subtitle: 'Used to match you with jobs.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _skillInput,
                  onSubmitted: (_) => _addSkill(),
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    hintText: 'Add a skill (e.g. Flutter) and press Enter',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Add skill',
                onPressed: _addSkill,
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.primary,
                ),
                icon: const Icon(Icons.add, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_skills.isEmpty)
            const Text('No skills yet.',
                style: TextStyle(color: AppColors.subtle))
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in _skills)
                  InputChip(
                    label: Text(s),
                    onDeleted: () => setState(
                      () => _skills = _skills.where((x) => x != s).toList(),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );

    final experience = _Section(
      title: 'Experience',
      trailing: TextButton.icon(
        onPressed: () => _editExperience(),
        icon: const Icon(Icons.add, size: 18),
        label: const Text('Add'),
      ),
      child: _experience.isEmpty
          ? const Text('No experience added.',
              style: TextStyle(color: AppColors.subtle))
          : Column(
              children: [
                for (var i = 0; i < _experience.length; i++)
                  _EntryTile(
                    icon: Icons.work_outline,
                    title: _experience[i].title,
                    lines: [
                      _experience[i].company,
                      _experience[i].period,
                      _experience[i].description,
                    ],
                    onEdit: () => _editExperience(i),
                    onDelete: () => setState(() => _experience =
                        [..._experience]..removeAt(i)),
                  ),
              ],
            ),
    );

    final education = _Section(
      title: 'Education',
      trailing: TextButton.icon(
        onPressed: () => _editEducation(),
        icon: const Icon(Icons.add, size: 18),
        label: const Text('Add'),
      ),
      child: _education.isEmpty
          ? const Text('No education added.',
              style: TextStyle(color: AppColors.subtle))
          : Column(
              children: [
                for (var i = 0; i < _education.length; i++)
                  _EntryTile(
                    icon: Icons.school_outlined,
                    title: _education[i].school,
                    lines: [_education[i].degree, _education[i].period],
                    onEdit: () => _editEducation(i),
                    onDelete: () => setState(
                        () => _education = [..._education]..removeAt(i)),
                  ),
              ],
            ),
    );

    final saveButton = LoadingButton(
      label: 'Save profile',
      loading: _saving,
      onPressed: _save,
    );

    const gap = SizedBox(height: 16);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: MaxWidthBox(
        maxWidth: 1100,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('My profile',
                style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 4),
            const Text(
              'Recruiters see this profile when you apply.',
              style: TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 20),
            if (desktop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 340,
                    child: Column(
                      children: [resumeCard, gap, strengthCard],
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        basics, gap, skills, gap, experience, gap,
                        education, const SizedBox(height: 24),
                        Align(
                          alignment: Alignment.centerRight,
                          child: SizedBox(width: 220, child: saveButton),
                        ),
                      ],
                    ),
                  ),
                ],
              )
            else ...[
              strengthCard, gap, resumeCard, gap, basics, gap, skills, gap,
              experience, gap, education, const SizedBox(height: 24),
              saveButton,
            ],
          ],
        ),
      ),
    );
  }
}

// ---------- Small building blocks ----------

class _Section extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  const _Section({
    required this.title,
    required this.child,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(title,
                      style: Theme.of(context).textTheme.titleMedium),
                ),
                ?trailing,
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(subtitle!,
                  style:
                      const TextStyle(color: AppColors.muted, fontSize: 13)),
            ],
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}

class _StrengthCard extends StatelessWidget {
  final CandidateProfile profile;
  const _StrengthCard({required this.profile});

  @override
  Widget build(BuildContext context) {
    final value = profile.completeness;
    final percent = (value * 100).round();
    final color = value >= 0.85
        ? AppColors.success
        : value >= 0.5
            ? AppColors.warning
            : AppColors.danger;

    return _Section(
      title: 'Profile strength',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                '$percent%',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: value,
                    minHeight: 8,
                    color: color,
                    backgroundColor: AppColors.divider,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final item in profile.checklist.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(
                    item.value
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color: item.value ? AppColors.success : AppColors.border,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    item.key,
                    style: TextStyle(
                      color: item.value ? AppColors.ink : AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              onPressed: () => context.go('/candidate/insights'),
              icon: const Icon(Icons.auto_awesome, size: 18),
              label: const Text('See what to improve with AI'),
            ),
          ),
        ],
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<String> lines;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _EntryTile({
    required this.icon,
    required this.title,
    required this.lines,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final visible = lines.where((l) => l.isNotEmpty).toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 20, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                for (final l in visible)
                  Text(l, style: const TextStyle(color: AppColors.muted)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Edit',
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, size: 20),
          ),
          IconButton(
            tooltip: 'Delete',
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline,
                size: 20, color: AppColors.danger),
          ),
        ],
      ),
    );
  }
}

/// Generic form dialog. Each field: (label, initial value, required, lines).
/// Returns the values in the same order, or null if cancelled.
Future<List<String>?> _showEntryDialog(
  BuildContext context, {
  required String title,
  required List<(String, String, bool, int)> fields,
}) {
  final controllers = [
    for (final f in fields) TextEditingController(text: f.$2),
  ];
  final formKey = GlobalKey<FormState>();

  return showDialog<List<String>>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 480,
        child: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < fields.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: TextFormField(
                      controller: controllers[i],
                      minLines: fields[i].$4,
                      maxLines: fields[i].$4 == 1 ? 1 : 8,
                      decoration: InputDecoration(labelText: fields[i].$1),
                      validator: fields[i].$3
                          ? (v) => v == null || v.trim().isEmpty
                              ? 'Obligatoire'
                              : null
                          : null,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            if (!formKey.currentState!.validate()) return;
            Navigator.of(context)
                .pop([for (final c in controllers) c.text.trim()]);
          },
          child: const Text('Save'),
        ),
      ],
    ),
  ).whenComplete(() {
    for (final c in controllers) {
      c.dispose();
    }
  });
}
