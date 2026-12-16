import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/brand_mark.dart';
import '../auth_scope.dart';

class AuthFrame extends StatelessWidget {
  const AuthFrame({
    super.key,
    required this.title,
    required this.description,
    required this.child,
  });
  final String title;
  final String description;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final slim = MediaQuery.sizeOf(context).width < 540;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const BrandMark(size: 30),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Smart Restaurant',
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(fontSize: 19),
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: slim
                ? const EdgeInsets.fromLTRB(20, 12, 20, 24)
                : const EdgeInsets.fromLTRB(24, 24, 24, 40),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 460),
              padding: EdgeInsets.all(slim ? 0 : 28),
              decoration: slim
                  ? null
                  : BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: AppTheme.gold.withValues(alpha: 0.16),
                      ),
                    ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!slim)
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: BrandMark(),
                    ),
                  if (!slim) const SizedBox(height: 24),
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(description),
                  const SizedBox(height: 24),
                  const AuthNotice(),
                  child,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AuthNotice extends StatelessWidget {
  const AuthNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final text = auth.error ?? auth.message;
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Semantics(
        liveRegion: true,
        child: Text(
          text,
          style: TextStyle(
            color: auth.error != null
                ? Theme.of(context).colorScheme.error
                : AppTheme.gold,
          ),
        ),
      ),
    );
  }
}

class SubmitButton extends StatelessWidget {
  const SubmitButton({super.key, required this.label, required this.onPressed});
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final busy = AuthScope.of(context).busy;
    return FilledButton(
      onPressed: busy ? null : onPressed,
      child: busy
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                semanticsLabel: 'Please wait',
              ),
            )
          : Text(label, textAlign: TextAlign.center),
    );
  }
}
