// The browser file picker: choosing a file from Drive, WhatsApp or the
// phone's storage can take more than 500 ms after the page gets the focus
// back. By default file_picker then reports "cancelled" and nothing is
// uploaded. Here only the input's real `cancel` event counts as a cancel.
import 'package:file_picker/file_picker.dart';
import 'package:file_picker_web/file_picker_web.dart';

WebOptions cvPickerWebOptions() =>
    const FilePickerWebOptions(cancelUploadOnWindowBlur: false);
