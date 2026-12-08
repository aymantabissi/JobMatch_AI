import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

class AppLogo extends StatelessWidget {
  /// Use `light: true` on dark backgrounds.
  final bool light;
  final double size;
  final VoidCallback? onTap;

  const AppLogo({super.key, this.light = false, this.size = 22, this.onTap});

  @override
  Widget build(BuildContext context) {
    final textColor = light ? Colors.white : AppColors.navy;

    final logo = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size * 1.45,
          height: size * 1.45,
          decoration: BoxDecoration(
            color: light ? Colors.white : AppColors.primary,
            borderRadius: BorderRadius.circular(size * 0.4),
          ),
          child: Icon(
            Icons.work_rounded,
            size: size * 0.9,
            color: light ? AppColors.primary : Colors.white,
          ),
        ),
        SizedBox(width: size * 0.45),
        Flexible(
          child: Text.rich(
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            TextSpan(
              children: [
                TextSpan(
                  text: 'JobMatch',
                  style: TextStyle(color: textColor),
                ),
                TextSpan(
                  text: ' AI',
                  style: TextStyle(
                    color: light ? const Color(0xFF9DB8F2) : AppColors.primary,
                  ),
                ),
              ],
            ),
            style: TextStyle(
              fontSize: size,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
        ),
      ],
    );

    if (onTap == null) return logo;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(onTap: onTap, child: logo),
    );
  }
}
