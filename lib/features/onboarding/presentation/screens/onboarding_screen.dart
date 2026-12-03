import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/app_prefs.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_theme.dart';

/// Two steps: what Transfarmation is, on one screen, then how you will use it.
///
/// Every line here must describe something the app does today.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  bool _choosingRole = false;
  String _role = 'Farmer';

  static const _steps = [
    _Step(
      Icons.menu_book_rounded,
      'Record',
      'Log sales and costs. See what you earn, spend and owe.',
      AppColors.primary,
    ),
    _Step(
      Icons.request_quote_rounded,
      'Plan',
      'Build a 24-month cash-flow plan to show your bank.',
      AppColors.accent,
    ),
    _Step(
      Icons.account_balance_rounded,
      'Finance',
      'Apply for a loan and keep track of repayments.',
      AppColors.secondary,
    ),
    _Step(
      Icons.storefront_rounded,
      'Sell',
      'Check dated market prices and read contract terms in plain words.',
      AppColors.marketplace,
    ),
  ];

  static const _extras = [
    (Icons.eco_rounded, 'Crop check by symptoms'),
    (Icons.cloud_rounded, 'Weather for your farm'),
    (Icons.event_rounded, 'Crop calendar'),
    (Icons.group_rounded, 'Savings groups'),
  ];

  static const _roles = [
    ('Farmer', Icons.agriculture_rounded, 'I grow crops or keep livestock',
        'Records, plan, loans, advice and prices'),
    ('Lender', Icons.account_balance_rounded, 'I finance farmers',
        'Review applications and repayments. Needs verification'),
    ('Buyer', Icons.storefront_rounded, 'I buy produce or contract growers',
        'Listings, contracts and traceability'),
    ('Expert', Icons.science_rounded, 'I advise farmers (agronomist / vet)',
        'Answer farmer cases. Needs verification'),
  ];

  Future<void> _finish() async {
    await AppPrefs.completeOnboarding(_role);
    if (mounted) context.go('/login');
  }

  /// For people who already have an account: no role question.
  Future<void> _signIn() async {
    await AppPrefs.markOnboardingSeen();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final wide = context.screenWidth >= 900;
    final panel = _choosingRole ? _rolePanel() : _overviewPanel(wide);

    return PopScope(
      canPop: !_choosingRole,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _choosingRole = false);
      },
      child: Scaffold(
        body: wide
            ? Row(
                children: [
                  const Expanded(flex: 5, child: _Hero(fill: true)),
                  Expanded(flex: 6, child: SafeArea(child: panel)),
                ],
              )
            : SafeArea(child: panel),
      ),
    );
  }

  /// Scrolling content with the action buttons pinned underneath.
  Widget _page({required List<Widget> children, required List<Widget> actions}) {
    return Column(
      children: [
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.md,
              AppSpacing.xl,
              AppSpacing.lg,
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: actions),
          ),
        ),
      ],
    );
  }

  Widget _primaryButton(String label, VoidCallback onPressed) => SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton(onPressed: onPressed, child: Text(label)),
      );

  Widget _overviewPanel(bool wide) {
    return _page(
      children: [
        if (!wide) const _Hero(fill: false),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.xl,
            AppSpacing.xl,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'From your field to your bank, in four steps',
                style: AppTextStyles.h3.copyWith(color: Palette.textPrimary),
              ),
              const SizedBox(height: AppSpacing.lg),
              for (var i = 0; i < _steps.length; i++)
                _StepRow(
                  number: i + 1,
                  step: _steps[i],
                  last: i == _steps.length - 1,
                ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Also included',
                style: AppTextStyles.labelLg.copyWith(
                  color: Palette.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final (icon, label) in _extras)
                    _Pill(icon: icon, label: label),
                ],
              ),
            ],
          ),
        ),
      ],
      actions: [
        _primaryButton('Get started', () => setState(() => _choosingRole = true)),
        TextButton(
          onPressed: _signIn,
          child: const Text('I already have an account'),
        ),
      ],
    );
  }

  Widget _rolePanel() {
    return _page(
      children: [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'How will you use Transfarmation?',
                style: AppTextStyles.h2.copyWith(color: Palette.textPrimary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'One account, many roles. You can change this later.',
                style: AppTextStyles.bodyMd.copyWith(
                  color: Palette.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xl),
              for (final (name, icon, who, gets) in _roles)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _RoleCard(
                    name: name,
                    icon: icon,
                    who: who,
                    gets: gets,
                    selected: _role == name,
                    onTap: () => setState(() => _role = name),
                  ),
                ),
            ],
          ),
        ),
      ],
      actions: [
        _primaryButton('Continue', _finish),
        TextButton(
          onPressed: () => setState(() => _choosingRole = false),
          child: const Text('Back'),
        ),
      ],
    );
  }
}

/// Brand, the one-sentence answer to "what is this?", and the three promises.
class _Hero extends StatelessWidget {
  /// True when the hero is its own full-height column on a wide screen.
  final bool fill;
  const _Hero({required this.fill});

  static const _promises = [
    (Icons.wifi_off_rounded, 'Works without signal'),
    (Icons.money_off_rounded, 'Free farmer tools'),
    (Icons.visibility_rounded, 'Levies shown openly'),
  ];

  @override
  Widget build(BuildContext context) {
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Image.asset(
                'assets/transfarmation_mark.png',
                width: fill ? 64 : 44,
                height: fill ? 64 : 44,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                'Transfarmation',
                style: AppTextStyles.h3.copyWith(color: Colors.white),
              ),
            ),
          ],
        ),
        SizedBox(height: fill ? AppSpacing.xxxl : AppSpacing.lg),
        Text(
          'Run your farm like a business',
          style: (fill ? AppTextStyles.displaySm : AppTextStyles.h1)
              .copyWith(color: Colors.white),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Your records, plan, loans and market prices in one app. '
          'Made for tobacco and tomato growers in Zimbabwe.',
          style: AppTextStyles.bodyLg.copyWith(
            color: Colors.white.withValues(alpha: 0.92),
            height: 1.5,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final (icon, label) in _promises)
              _Pill(icon: icon, label: label, onDark: true),
          ],
        ),
      ],
    );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: fill
            ? null
            : const BorderRadius.vertical(
                bottom: Radius.circular(AppRadius.xxl),
              ),
      ),
      child: fill
          ? SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.huge),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: content,
                  ),
                ),
              ),
            )
          : Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: content,
            ),
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool onDark;

  const _Pill({required this.icon, required this.label, this.onDark = false});

  @override
  Widget build(BuildContext context) {
    final fg = onDark ? Colors.white : Palette.textPrimary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: onDark ? Colors.white.withValues(alpha: 0.16) : Palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(
          color: onDark ? Colors.white.withValues(alpha: 0.25) : Palette.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: onDark ? Colors.white : AppColors.primary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(label, style: AppTextStyles.labelSm.copyWith(color: fg)),
          ),
        ],
      ),
    );
  }
}

class _Step {
  final IconData icon;
  final String title;
  final String text;
  final Color color;
  const _Step(this.icon, this.title, this.text, this.color);
}

/// One step of the journey, joined to the next by a line.
class _StepRow extends StatelessWidget {
  final int number;
  final _Step step;
  final bool last;

  const _StepRow({required this.number, required this.step, required this.last});

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: step.color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(step.icon, color: step.color, size: 22),
              ),
              if (!last)
                Expanded(child: Container(width: 2, color: Palette.border)),
            ],
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$number. ${step.title}',
                    style: AppTextStyles.labelLg.copyWith(
                      color: Palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    step.text,
                    style: AppTextStyles.bodySm.copyWith(
                      color: Palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final String name;
  final IconData icon;
  final String who;
  final String gets;
  final bool selected;
  final VoidCallback onTap;

  const _RoleCard({
    required this.name,
    required this.icon,
    required this.who,
    required this.gets,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: selected ? Palette.primarySurface : Palette.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: selected ? AppColors.primary : Palette.border,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: AppColors.primary, size: 28),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: AppTextStyles.labelLg.copyWith(
                        color: Palette.textPrimary,
                      ),
                    ),
                    Text(
                      who,
                      style: AppTextStyles.bodySm.copyWith(
                        color: Palette.textPrimary,
                      ),
                    ),
                    Text(
                      gets,
                      style: AppTextStyles.caption.copyWith(
                        color: Palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                const Icon(Icons.check_circle_rounded, color: AppColors.primary),
            ],
          ),
        ),
      ),
    );
  }
}
