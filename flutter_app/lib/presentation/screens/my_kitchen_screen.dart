import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/kitchen_scaler.dart';
import '../../domain/models/recipe_models.dart';
import '../providers/app_providers.dart';
import 'recipe_discovery_screen.dart';

/// Kitchen setup & preferences screen matching Figma `02 My Kitchen (1:3)`.
/// When [isInitialSetup] is true, acts as the first-launch onboarding gate before
/// entering [RecipeDiscoveryScreen].
class MyKitchenScreen extends ConsumerStatefulWidget {
  const MyKitchenScreen({
    super.key,
    this.isInitialSetup = false,
  });

  final bool isInitialSetup;

  @override
  ConsumerState<MyKitchenScreen> createState() => _MyKitchenScreenState();
}

class _MyKitchenScreenState extends ConsumerState<MyKitchenScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _onFinishPressed() async {
    final notifier = ref.read(kitchenProfileProvider.notifier);
    await notifier.completeKitchenSetup();
    if (!mounted) return;

    if (widget.isInitialSetup) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => const RecipeDiscoveryScreen(),
        ),
      );
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalogAsync = ref.watch(catalogProvider);
    final profileAsync = ref.watch(kitchenProfileProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('ครัวของฉัน', style: AppTypography.titleMedium),
        leading: widget.isInitialSetup
            ? null
            : IconButton(
                icon: const Icon(Icons.chevron_left, size: 28),
                onPressed: () => Navigator.of(context).pop(),
              ),
        automaticallyImplyLeading: !widget.isInitialSetup,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  widget.isInitialSetup ? 'ตั้งค่าเริ่มต้น' : 'จำค่าไว้แล้ว',
                  style: AppTypography.labelBold.copyWith(fontSize: 11),
                ),
              ),
            ),
          ),
        ],
      ),
      body: catalogAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => _ErrorStateView(
          message: 'ไม่สามารถโหลดข้อมูลวัตถุดิบได้: $err',
          onRetry: () => ref.invalidate(catalogProvider),
        ),
        data: (catalog) {
          return profileAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => _ErrorStateView(
              message: 'ไม่สามารถโหลดข้อมูลครัวของคุณได้: $err',
              onRetry: () => ref.invalidate(kitchenProfileProvider),
            ),
            data: (profile) => Column(
              children: [
                Expanded(child: _buildContent(context, catalog, profile)),
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  decoration: const BoxDecoration(
                    color: AppColors.background,
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: FilledButton(
                    onPressed: _onFinishPressed,
                    child: Text(
                      widget.isInitialSetup
                          ? 'บันทึกและเข้าสู่หน้าหลัก'
                          : 'บันทึกการตั้งค่าครัว',
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    IngredientsCatalog catalog,
    UserKitchenProfile profile,
  ) {
    final notifier = ref.read(kitchenProfileProvider.notifier);
    final addedIds = profile.ingredients.map((i) => i.canonicalId).toSet();

    final query = _searchQuery.trim().toLowerCase();
    final filteredCatalog = catalog.freshIngredients.where((item) {
      if (query.isEmpty) return true;
      return item.nameTh.toLowerCase().contains(query) ||
          item.yoloLabel.toLowerCase().contains(query) ||
          item.aliases.any((a) => a.toLowerCase().contains(query));
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Text(
          'ตั้งค่าครั้งเดียว ระบบใช้กรองเมนูและความปลอดภัยให้ตลอด',
          style: AppTypography.bodySmall,
        ),
        const SizedBox(height: 16),

        // 1. Voice Persona Selector (Mako vs Neno)
        const Text('คู่หูเชฟเสียงพากย์', style: AppTypography.titleMedium),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _PersonaOptionTile(
                title: 'เพื่อนใจดี',
                subtitle: 'เสียง Mako · ใจเย็น เป็นกันเอง',
                selected: profile.voicePersona != 'pro',
                onTap: () => notifier.setVoicePersona('buddy'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PersonaOptionTile(
                title: 'เชฟสายเป๊ะ',
                subtitle: 'เสียง Neno · มีหลักการ สอนทำ',
                selected: profile.voicePersona == 'pro',
                onTap: () => notifier.setVoicePersona('pro'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),

        // 2. Equipment Management
        const Text('อุปกรณ์ที่มี', style: AppTypography.titleMedium),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: catalog.equipmentCatalog.map((eq) {
            final isChecked = profile.equipmentIds.contains(eq.id);
            return _TogglePillTile(
              label: eq.nameTh,
              selected: isChecked,
              onTap: () => notifier.toggleEquipment(eq.id),
            );
          }).toList(),
        ),
        const SizedBox(height: 22),

        // 3. Pantry Staples
        const Text('ของติดบ้าน & เครื่องปรุง', style: AppTypography.titleMedium),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: catalog.pantryStaples.map((pantry) {
            final isSelected = profile.pantryIds.contains(pantry.id);
            return _TogglePillTile(
              label: pantry.nameTh,
              selected: isSelected,
              onTap: () => notifier.togglePantry(pantry.id),
            );
          }).toList(),
        ),
        const SizedBox(height: 22),

        // 4. Dietary Restrictions & Safety Disclaimer
        Text(
          'ข้อจำกัด & อาการแพ้ (กรองปลอดภัย)',
          style: AppTypography.titleMedium.copyWith(color: AppColors.alertCoral),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: catalog.dietaryBlacklistCatalog.map((item) {
            final isRestricted = profile.dietaryRestrictions.contains(item.id);
            return _TogglePillTile(
              label: item.nameTh,
              selected: isRestricted,
              isAlert: true,
              onTap: () => notifier.toggleDietaryRestriction(item.id),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.alertCoralBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.alertCoralBorder.withValues(alpha: 0.45)),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.shield_outlined, color: AppColors.alertCoral, size: 18),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  UserKitchenProfile.kSafetyDisclaimerTh,
                  style: TextStyle(color: AppColors.alertCoral, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // 5. Fresh Ingredients Quick Manager (preserves search-by-alias & portion/prep editing)
        const Text('วัตถุดิบในครัวของคุณ', style: AppTypography.titleMedium),
        const SizedBox(height: 10),
        TextField(
          controller: _searchController,
          onChanged: (v) => setState(() => _searchQuery = v),
          decoration: InputDecoration(
            hintText: 'ค้นหาวัตถุดิบ (เช่น หมูบด, ไข่, คะน้า)...',
            hintStyle: AppTypography.bodySmall,
            prefixIcon: const Icon(Icons.search, color: AppColors.inkSecondary),
            filled: true,
            fillColor: AppColors.surfaceSubtle,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: filteredCatalog.map((item) {
            final alreadyAdded = addedIds.contains(item.id);
            return ActionChip(
              backgroundColor:
                  alreadyAdded ? AppColors.inkPrimary : AppColors.surfaceSubtle,
              side: BorderSide.none,
              label: Text(
                item.nameTh,
                style: TextStyle(
                  color: alreadyAdded ? Colors.white : AppColors.inkPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: alreadyAdded
                  ? null
                  : () => notifier.addIngredient(item),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        if (profile.ingredients.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: const Column(
              children: [
                Icon(Icons.kitchen_outlined, size: 32, color: AppColors.inkSecondary),
                SizedBox(height: 8),
                Text(
                  'ยังไม่มีวัตถุดิบในครัวของคุณ',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 4),
                Text(
                  'เลือกวัตถุดิบจากรายการด้านบนเพื่อกำหนดปริมาณและสถานะการเตรียม',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySmall,
                ),
              ],
            ),
          )
        else
          ...profile.ingredients.map((ing) {
            final catalogItem = catalog.findFreshById(ing.canonicalId);
            final supportedStates = catalogItem?.supportedPrepStates ??
                const [PreparationState.raw];

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.check_circle_outline,
                          size: 18, color: AppColors.inkPrimary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(ing.nameTh, style: AppTypography.titleMedium),
                      ),
                      IconButton(
                        tooltip: 'ลบวัตถุดิบ ${ing.nameTh}',
                        icon: const Icon(Icons.close,
                            size: 18, color: AppColors.inkSecondary),
                        onPressed: () =>
                            notifier.removeIngredient(ing.canonicalId),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text('ปริมาณโดยประมาณ:', style: AppTypography.bodySmall),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: RoughPortion.values.map((p) {
                      return ChoiceChip(
                        selected: ing.portion == p,
                        label: Text(p.labelTh),
                        onSelected: (_) => notifier.updateIngredientPortion(
                          ing.canonicalId,
                          p,
                        ),
                      );
                    }).toList(),
                  ),
                  if (supportedStates.length > 1) ...[
                    const SizedBox(height: 8),
                    const Text('สถานะวัตถุดิบ:', style: AppTypography.bodySmall),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: supportedStates.map((prepState) {
                        return ChoiceChip(
                          selected: ing.preparationState == prepState,
                          label: Text(prepState.labelTh),
                          onSelected: (_) => notifier.updateIngredientPrepState(
                            ing.canonicalId,
                            prepState,
                            catalog,
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            );
          }),
      ],
    );
  }
}

class _PersonaOptionTile extends StatelessWidget {
  const _PersonaOptionTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? AppColors.inkPrimary : AppColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.inkPrimary : AppColors.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.record_voice_over_outlined,
                  size: 16,
                  color: selected ? Colors.white : AppColors.inkPrimary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : AppColors.inkPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11,
                color: selected ? Colors.white70 : AppColors.inkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TogglePillTile extends StatelessWidget {
  const _TogglePillTile({
    required this.label,
    required this.selected,
    required this.onTap,
    this.isAlert = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool isAlert;

  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? (isAlert ? AppColors.alertCoralBg : AppColors.inkPrimary)
        : AppColors.surfaceSubtle;
    final fg = selected
        ? (isAlert ? AppColors.alertCoral : Colors.white)
        : AppColors.inkPrimary;
    final border = selected && isAlert
        ? AppColors.alertCoralBorder
        : (selected ? AppColors.inkPrimary : Colors.transparent);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              selected ? Icons.check : Icons.circle_outlined,
              size: 14,
              color: selected ? fg : AppColors.inkSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorStateView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorStateView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 42, color: AppColors.alertCoral),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('ลองใหม่'),
            ),
          ],
        ),
      ),
    );
  }
}
