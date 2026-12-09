import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/dio_client.dart';
import '../core/format.dart';
import '../core/platform/picker_options.dart';
import '../core/theme.dart';
import '../core/toast.dart';
import '../data/profile_repository.dart';
import '../models/candidate_profile.dart';
import '../providers/profile_provider.dart';

/// Lets the candidate pick a PDF and uploads it to the profile.
/// Returns true on success.
Future<bool> pickAndUploadCv(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);

  try {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      webOptions: cvPickerWebOptions(),
    );
    if (file == null) return false; // cancelled

    final size = file.lengthSync() ?? await file.length() ?? 0;
    if (size > ProfileRepository.maxCvBytes) {
      showToast(messenger, 'Le CV ne doit pas dépasser 5 Mo',
          type: ToastType.error);
      return false;
    }

    // Bytes work the same on web and mobile
    final bytes = await file.readAsBytes();
    await ref.read(profileRepositoryProvider).uploadCv(bytes, file.name);
    ref.invalidate(myProfileProvider);
    showToast(messenger, 'Resume uploaded', type: ToastType.success);
    return true;
  } catch (e) {
    showToast(messenger, apiError(e), type: ToastType.error);
    return false;
  }
}

/// Asks the backend for a 5-minute link, then opens the PDF in a new tab
/// (web) or in the browser / PDF viewer (mobile).
Future<void> openCv(
  BuildContext context,
  Future<String> Function() getLink,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final url = await getLink();
    final ok = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );
    if (!ok) showToast(messenger, "Impossible d'ouvrir le CV", type: ToastType.error);
  } catch (e) {
    showToast(messenger, apiError(e), type: ToastType.error);
  }
}

/// Row showing a CV file: icon, name, size/date and action buttons.
class CvTile extends StatelessWidget {
  final CvInfo cv;
  final VoidCallback? onView;
  final List<Widget> actions;

  const CvTile({
    super.key,
    required this.cv,
    this.onView,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFFDECEC),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'PDF',
              style: TextStyle(
                color: AppColors.danger,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cv.originalName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  [
                    cv.sizeLabel,
                    if (cv.uploadedAt != null) formatDate(cv.uploadedAt),
                  ].join(' · '),
                  style: const TextStyle(
                    color: AppColors.subtle,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          if (onView != null)
            IconButton(
              tooltip: 'View resume',
              onPressed: onView,
              icon: const Icon(Icons.open_in_new, size: 20),
            ),
          ...actions,
        ],
      ),
    );
  }
}

/// Placeholder shown when there is no CV yet.
class NoCvBox extends StatelessWidget {
  final String message;
  final VoidCallback? onUpload;
  final bool uploading;

  const NoCvBox({
    super.key,
    required this.message,
    this.onUpload,
    this.uploading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Icon(Icons.upload_file, color: AppColors.warning),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: AppColors.warning),
            ),
          ),
          if (onUpload != null) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: uploading ? null : onUpload,
              child: uploading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Upload PDF'),
            ),
          ],
        ],
      ),
    );
  }
}
