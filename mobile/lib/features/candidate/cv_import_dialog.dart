import 'package:material_ui/material_ui.dart';

import '../../core/responsive.dart';
import '../../core/theme.dart';
import '../../models/candidate_profile.dart';

/// What the candidate chose to import from the CV analysis.
class CvImportSelection {
  final String? headline;
  final String? location;
  final String? phone;
  final String? about;
  final List<String> skills;
  final List<Experience> experience;
  final List<Education> education;

  const CvImportSelection({
    this.headline,
    this.location,
    this.phone,
    this.about,
    this.skills = const [],
    this.experience = const [],
    this.education = const [],
  });

  int get count =>
      [headline, location, phone, about].where((v) => v != null).length +
      skills.length +
      experience.length +
      education.length;
}

String experienceKey(Experience e) =>
    '${e.title}|${e.company}'.toLowerCase().trim();

String educationKey(Education e) =>
    '${e.school}|${e.degree}'.toLowerCase().trim();

/// Shows what was found in the CV. Everything new is pre-selected; things
/// already in the profile are shown as "already in your profile".
Future<CvImportSelection?> showCvImportDialog(
  BuildContext context, {
  required CandidateProfile found,
  required CandidateProfile current,
}) {
  return showDialog<CvImportSelection>(
    context: context,
    builder: (_) => _CvImportDialog(found: found, current: current),
  );
}

class _CvImportDialog extends StatefulWidget {
  final CandidateProfile found;
  final CandidateProfile current;

  const _CvImportDialog({required this.found, required this.current});

  @override
  State<_CvImportDialog> createState() => _CvImportDialogState();
}

class _CvImportDialogState extends State<_CvImportDialog> {
  late final Map<String, bool> _fields;
  late final Set<String> _skills;
  late final Set<int> _experience;
  late final Set<int> _education;

  late final Set<String> _currentSkills;
  late final Set<String> _currentExperience;
  late final Set<String> _currentEducation;

  @override
  void initState() {
    super.initState();
    final f = widget.found;
    final c = widget.current;

    // A text field is pre-selected when the CV has a value and the profile
    // is empty (we don't overwrite what the candidate wrote, unless asked)
    bool preselect(String found, String current) =>
        found.isNotEmpty && current.isEmpty;

    _fields = {
      'headline': preselect(f.headline, c.headline),
      'location': preselect(f.location, c.location),
      'phone': preselect(f.phone, c.phone),
      'about': preselect(f.about, c.about),
    };

    _currentSkills = c.skills.map((s) => s.toLowerCase()).toSet();
    _currentExperience = c.experience.map(experienceKey).toSet();
    _currentEducation = c.education.map(educationKey).toSet();

    _skills = f.skills
        .where((s) => !_currentSkills.contains(s.toLowerCase()))
        .toSet();
    _experience = {
      for (var i = 0; i < f.experience.length; i++)
        if (!_currentExperience.contains(experienceKey(f.experience[i]))) i,
    };
    _education = {
      for (var i = 0; i < f.education.length; i++)
        if (!_currentEducation.contains(educationKey(f.education[i]))) i,
    };
  }

  CvImportSelection get _selection {
    final f = widget.found;
    String? pick(String key, String value) =>
        _fields[key]! && value.isNotEmpty ? value : null;

    return CvImportSelection(
      headline: pick('headline', f.headline),
      location: pick('location', f.location),
      phone: pick('phone', f.phone),
      about: pick('about', f.about),
      // Keep the CV order
      skills: f.skills.where(_skills.contains).toList(),
      experience: [
        for (var i = 0; i < f.experience.length; i++)
          if (_experience.contains(i)) f.experience[i],
      ],
      education: [
        for (var i = 0; i < f.education.length; i++)
          if (_education.contains(i)) f.education[i],
      ],
    );
  }

  bool get _nothingFound {
    final f = widget.found;
    return f.headline.isEmpty &&
        f.location.isEmpty &&
        f.phone.isEmpty &&
        f.about.isEmpty &&
        f.skills.isEmpty &&
        f.experience.isEmpty &&
        f.education.isEmpty;
  }

  Widget _title(String text, {String? trailing}) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ),
            if (trailing != null)
              Text(
                trailing,
                style: const TextStyle(color: AppColors.subtle, fontSize: 12.5),
              ),
          ],
        ),
      );

  Widget _fieldTile(String key, String label, String found, String current) {
    if (found.isEmpty) return const SizedBox.shrink();
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: _fields[key],
      onChanged: (v) => setState(() => _fields[key] = v ?? false),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            found,
            maxLines: key == 'about' ? 4 : 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (current.isNotEmpty && current != found)
            Text(
              'Replaces: $current',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.warning, fontSize: 12),
            ),
        ],
      ),
    );
  }

  Widget _entryTile({
    required bool selected,
    required bool already,
    required String title,
    required String subtitle,
    required ValueChanged<bool> onChanged,
  }) {
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: selected,
      onChanged: already ? null : (v) => onChanged(v ?? false),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(
        already ? 'Already in your profile' : subtitle,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: already ? const TextStyle(color: AppColors.subtle) : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.found;
    final c = widget.current;
    final selection = _selection;
    final newSkills = f.skills
        .where((s) => !_currentSkills.contains(s.toLowerCase()))
        .toList();

    final content = _nothingFound
        ? const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'We could not find profile information in this CV. '
              'You can fill your profile manually.',
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Choose what to add to your profile. You can still edit '
                'everything before saving.',
                style: TextStyle(color: AppColors.muted),
              ),
              if ([f.headline, f.location, f.phone, f.about]
                  .any((v) => v.isNotEmpty)) ...[
                _title('About you'),
                _fieldTile('headline', 'Headline', f.headline, c.headline),
                _fieldTile('location', 'Location', f.location, c.location),
                _fieldTile('phone', 'Phone', f.phone, c.phone),
                _fieldTile('about', 'Summary', f.about, c.about),
              ],
              if (f.skills.isNotEmpty) ...[
                _title(
                  'Skills',
                  trailing: '${_skills.length}/${newSkills.length} selected',
                ),
                if (newSkills.isEmpty)
                  const Text(
                    'All these skills are already in your profile.',
                    style: TextStyle(color: AppColors.subtle),
                  )
                else ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final s in newSkills)
                        FilterChip(
                          label: Text(s),
                          selected: _skills.contains(s),
                          showCheckmark: true,
                          onSelected: (v) => setState(
                            () => v ? _skills.add(s) : _skills.remove(s),
                          ),
                        ),
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => setState(() {
                        _skills.length == newSkills.length
                            ? _skills.clear()
                            : _skills.addAll(newSkills);
                      }),
                      child: Text(
                        _skills.length == newSkills.length
                            ? 'Unselect all'
                            : 'Select all',
                      ),
                    ),
                  ),
                ],
              ],
              if (f.experience.isNotEmpty) ...[
                _title('Experience'),
                for (var i = 0; i < f.experience.length; i++)
                  _entryTile(
                    selected: _experience.contains(i),
                    already: _currentExperience
                        .contains(experienceKey(f.experience[i])),
                    title: f.experience[i].title,
                    subtitle: [f.experience[i].company, f.experience[i].period]
                        .where((s) => s.isNotEmpty)
                        .join(' · '),
                    onChanged: (v) => setState(
                      () => v ? _experience.add(i) : _experience.remove(i),
                    ),
                  ),
              ],
              if (f.education.isNotEmpty) ...[
                _title('Education'),
                for (var i = 0; i < f.education.length; i++)
                  _entryTile(
                    selected: _education.contains(i),
                    already: _currentEducation
                        .contains(educationKey(f.education[i])),
                    title: f.education[i].degree.isNotEmpty
                        ? f.education[i].degree
                        : f.education[i].school,
                    subtitle: [
                      if (f.education[i].degree.isNotEmpty)
                        f.education[i].school,
                      f.education[i].period,
                    ].where((s) => s.isNotEmpty).join(' · '),
                    onChanged: (v) => setState(
                      () => v ? _education.add(i) : _education.remove(i),
                    ),
                  ),
              ],
            ],
          );

    return Dialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: context.isMobile ? 12 : 40,
        vertical: 24,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 22, 12, 0),
              child: Row(
                children: [
                  const Icon(Icons.auto_awesome, color: AppColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Found in your CV',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
                child: content,
              ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: selection.count == 0
                        ? null
                        : () => Navigator.of(context).pop(selection),
                    child: Text('Import ${selection.count} items'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
