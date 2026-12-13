import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/brand_mark.dart';
import 'widgets/dining_illustration.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0.85, -0.1),
            radius: 1.1,
            colors: [AppTheme.gold.withValues(alpha: 0.07), AppTheme.charcoal],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              final padding = wide ? 56.0 : 24.0;

              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Center(
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 1240),
                      padding: EdgeInsets.all(padding),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _BrandHeader(),
                          SizedBox(height: wide ? 72 : 40),
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
                            duration: reduceMotion
                                ? Duration.zero
                                : const Duration(milliseconds: 750),
                            curve: Curves.easeOutCubic,
                            builder: (context, value, child) {
                              return Opacity(
                                opacity: value,
                                child: Transform.translate(
                                  offset: Offset(0, (1 - value) * 16),
                                  child: child,
                                ),
                              );
                            },
                            child: wide
                                ? const Row(
                                    children: [
                                      Expanded(
                                        child: _WelcomeMessage(wide: true),
                                      ),
                                      SizedBox(width: 56),
                                      Expanded(child: DiningIllustration()),
                                    ],
                                  )
                                : const Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Center(
                                        child: DiningIllustration(
                                          compact: true,
                                        ),
                                      ),
                                      SizedBox(height: 32),
                                      _WelcomeMessage(wide: false),
                                    ],
                                  ),
                          ),
                          SizedBox(height: wide ? 80 : 48),
                          const _WelcomeFooter(),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const BrandMark(),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            'Smart Restaurant',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.5),
          ),
        ),
      ],
    );
  }
}

class _WelcomeMessage extends StatelessWidget {
  const _WelcomeMessage({required this.wide});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('A BETTER WAY TO DINE', style: textTheme.labelSmall),
        const SizedBox(height: 20),
        Semantics(
          header: true,
          child: Text(
            'Scan. Order. Enjoy.',
            style: textTheme.displayLarge?.copyWith(fontSize: wide ? 76 : 50),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Your table. Your taste. Your time.',
          style: textTheme.titleMedium?.copyWith(color: AppTheme.gold),
        ),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 450),
          child: Text(
            'A simpler way to dine in: scan your table’s QR code, '
            'explore the menu, and order at your own pace. '
            'More time to enjoy every moment.',
            style: textTheme.bodyLarge,
          ),
        ),
        const SizedBox(height: 32),
        FilledButton.icon(
          onPressed: () {
            Navigator.of(context).pushNamed('/login');
          },
          label: const Text('Get Started'),
          icon: const Icon(Icons.arrow_forward_rounded, size: 20),
          iconAlignment: IconAlignment.end,
        ),
        const SizedBox(height: 14),
        Text(
          'Development preview · Ordering is coming soon.',
          style: textTheme.bodySmall?.copyWith(
            color: AppTheme.muted,
            height: 1.6,
          ),
        ),
      ],
    );
  }
}

class _WelcomeFooter extends StatelessWidget {
  const _WelcomeFooter();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Divider(color: AppTheme.gold.withValues(alpha: 0.15)),
        const SizedBox(height: 16),
        Text(
          'GOOD FOOD. GREAT COMPANY. LESS WAITING.',
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: AppTheme.muted, fontSize: 10, height: 1.8),
        ),
      ],
    );
  }
}
