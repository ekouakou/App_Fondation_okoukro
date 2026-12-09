import 'package:flutter/material.dart';
import '../../config/app_colors.dart';
import '../../config/app_dimensions.dart';
import '../../services/theme_service.dart';

/// Sélecteur d'année réutilisable au format pilule (identique au tableau de bord).
class YearSelectorPill extends StatelessWidget {
  final int selectedYear;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  const YearSelectorPill({
    super.key,
    required this.selectedYear,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = ThemeService().isDarkMode ||
        Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(isDarkMode),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.getBorderColor(isDarkMode)),
        boxShadow: AppDimensions.getBottomSheetShadow(context),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildArrow(Icons.chevron_left_rounded, onPrevious),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              '$selectedYear',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.getTextColor(isDarkMode),
              ),
            ),
          ),
          _buildArrow(Icons.chevron_right_rounded, onNext),
        ],
      ),
    );
  }

  Widget _buildArrow(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Icon(icon, size: 18, color: AppColors.primary),
      ),
    );
  }
}
