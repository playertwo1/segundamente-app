import 'package:flutter/material.dart';
import 'package:memex/ui/core/cards/native_widget_factory.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/ui/core/widgets/back_button.dart';
import 'package:memex/ui/core/themes/app_colors.dart';

@visibleForTesting
String insightTemplateBuildError(String templateId) =>
    UserStorage.l10n.operationFailed(templateId);

class InsightTemplateGalleryPage extends StatelessWidget {
  const InsightTemplateGalleryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final items = UserStorage.l10n.insightTemplateGalleryItems;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          UserStorage.l10n.insightTemplateGalleryTitle,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        centerTitle: true,
        backgroundColor: AppColors.background,
        surfaceTintColor: AppColors.background,
        elevation: 0,
        leading: const AppBackButton(),
      ),
      backgroundColor: AppColors.background,
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _buildScopeBanner(context),
          for (final item in items)
            _buildSection(item.label, item.templateId, item.data),
        ],
      ),
    );
  }

  Widget _buildScopeBanner(BuildContext context) {
    final isPt = (Localizations.maybeLocaleOf(context)?.languageCode ?? 'pt')
        .toLowerCase()
        .startsWith('pt');
    return Container(
      key: const ValueKey('insight_template_scope_banner'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: HorizonteTokens.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: HorizonteTokens.divider),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: HorizonteTokens.copper,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isPt
                  ? 'Prévia local: usa apenas tarefas e registros escolhidos antes de gerar.'
                  : 'Local preview: uses only selected tasks and journal records before generating.',
              style: const TextStyle(
                fontSize: 13,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection(
      String label, String templateId, Map<String, dynamic> data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8, top: 22),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        NativeWidgetFactory.build(templateId, data) ??
            Container(
              padding: const EdgeInsets.all(20),
              color: AppColors.dangerSurface,
              child: Text(
                insightTemplateBuildError(templateId),
                style: const TextStyle(color: AppColors.danger),
              ),
            ),
      ],
    );
  }
}
