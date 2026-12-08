import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

/// "What / Where / Find jobs" search box.
/// One row when wide (>= 640px available), stacked when narrow.
class JobSearchBar extends StatefulWidget {
  final void Function(String what, String where) onSearch;
  final String initialWhat;
  final String initialWhere;

  const JobSearchBar({
    super.key,
    required this.onSearch,
    this.initialWhat = '',
    this.initialWhere = '',
  });

  @override
  State<JobSearchBar> createState() => _JobSearchBarState();
}

class _JobSearchBarState extends State<JobSearchBar> {
  late final _what = TextEditingController(text: widget.initialWhat);
  late final _where = TextEditingController(text: widget.initialWhere);

  @override
  void dispose() {
    _what.dispose();
    _where.dispose();
    super.dispose();
  }

  void _submit() => widget.onSearch(_what.text.trim(), _where.text.trim());

  Widget _field(
    TextEditingController controller,
    String hint,
    IconData icon,
  ) {
    return TextField(
      controller: controller,
      onSubmitted: (_) => _submit(),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, size: 20, color: AppColors.ink),
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final what = _field(_what, 'Job title, keywords, or company', Icons.search);
    final where = _field(_where, 'City or "remote"', Icons.place_outlined);
    final button = ElevatedButton(
      onPressed: _submit,
      child: const Text('Find jobs'),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 640;

        final box = BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x14000000),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        );

        if (wide) {
          return Container(
            decoration: box,
            padding: const EdgeInsets.fromLTRB(4, 6, 6, 6),
            child: Row(
              children: [
                Expanded(flex: 6, child: what),
                Container(width: 1, height: 32, color: AppColors.divider),
                Expanded(flex: 4, child: where),
                button,
              ],
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: box,
              child: Column(
                children: [what, const Divider(), where],
              ),
            ),
            const SizedBox(height: 12),
            button,
          ],
        );
      },
    );
  }
}
