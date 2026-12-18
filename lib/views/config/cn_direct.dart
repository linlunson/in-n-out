import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 进阶配置 → 国内直连兜底：京东、微信这类纯国内应用不该被 MATCH 送进
/// 机场节点。开关控制是否在下发配置里插入这组直连规则。
class CnDirectView extends ConsumerWidget {
  const CnDirectView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    return BaseScaffold(
      title: appLocalizations.cnDirectFallback,
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16).copyWith(
          top: context.contentTopPadding,
          bottom: 16,
        ),
        children: [
          generateSection(
            items: [
              ConfigToggleItem(
                title: (l10n) => l10n.cnDirectFallback,
                selector: appSettingProvider.select(
                  (state) => state.cnDirectFallback,
                ),
                onChanged: (ref, value) {
                  ref
                      .read(appSettingProvider.notifier)
                      .update((state) => state.copyWith(cnDirectFallback: value));
                  ref
                      .read(setupActionProvider.notifier)
                      .applyProfileDebounce(force: true);
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            appLocalizations.cnDirectFallbackDesc,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
