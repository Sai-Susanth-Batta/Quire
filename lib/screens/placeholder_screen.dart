import 'package:material_ui/material_ui.dart';

import '../providers/navigation_provider.dart';
import '../theme/quire_colors.dart';
import '../theme/quire_theme.dart';

/// Clean placeholder view for upcoming phases (Academics, Calendar, Pages).
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({
    super.key,
    required this.tab,
    required this.phaseLabel,
    required this.description,
    required this.highlights,
  });

  final QuireTab tab;
  final String phaseLabel;
  final String description;
  final List<String> highlights;

  @override
  Widget build(BuildContext context) {
    final colors = QuireColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isDesktop = MediaQuery.sizeOf(context).width >= 800;
    final useEditorialTitle = tab == QuireTab.pages;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        isDesktop ? 36 : 20,
        isDesktop ? 42 : 16,
        isDesktop ? 36 : 20,
        isDesktop ? 48 : 112,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                tab.label,
                style: useEditorialTitle
                    ? QuireTypography.editorial(
                        color: colors.textPrimary,
                        fontSize: 38,
                        fontWeight: FontWeight.w600,
                      )
                    : textTheme.headlineLarge,
              ),
              Padding(
                padding: EdgeInsets.only(bottom: useEditorialTitle ? 5 : 3),
                child: Text(
                  tab.accentPhrase,
                  style: QuireTypography.editorial(
                    color: colors.textMuted,
                    fontSize: 22,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(QuireRadius.card),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: colors.accentSoft,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(tab.icon, size: 21, color: colors.accent),
                    ),
                    const SizedBox(width: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colors.elevated,
                        borderRadius: BorderRadius.circular(QuireRadius.pill),
                        border: Border.all(color: colors.border),
                      ),
                      child: Text(
                        phaseLabel,
                        style: QuireTypography.mono(
                          color: colors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  '${tab.label} is coming soon',
                  style: textTheme.titleMedium?.copyWith(fontSize: 17),
                ),
                const SizedBox(height: 8),
                Text(
                  description,
                  style: textTheme.bodyLarge?.copyWith(
                    fontSize: 14.5,
                    color: colors.textMuted,
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final item in highlights)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: colors.elevated,
                          borderRadius: BorderRadius.circular(QuireRadius.pill),
                          border: Border.all(color: colors.border),
                        ),
                        child: Text(
                          item,
                          style: textTheme.labelMedium?.copyWith(
                            color: colors.textPrimary.withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
