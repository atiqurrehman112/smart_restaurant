import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../catalog/models/menu_models.dart';
import '../auth/models/auth_account.dart';
import '../customer/customer_scope.dart';
import '../customer/customer_controller.dart';
import 'conversation.dart';
import 'chat_messages.dart';
import 'waiter_filters.dart';
import 'recommendations.dart';

class WaiterButton extends StatelessWidget {
  const WaiterButton({super.key});
  @override
  Widget build(BuildContext context) {
    final account = context
        .dependOnInheritedWidgetOfExactType<CustomerScope>()
        ?.notifier
        ?.auth
        .account;
    if (account == null ||
        account.role != AppRole.customer ||
        !account.hasAccess ||
        MediaQuery.viewInsetsOf(context).bottom > 0) {
      return const SizedBox.shrink();
    }
    return FloatingActionButton(
      key: const ValueKey('waiter-launch'),
      tooltip: 'Smart AI Waiter',
      heroTag: null,
      shape: const CircleBorder(side: BorderSide(color: Color(0xffffdc96))),
      backgroundColor: AppTheme.gold,
      foregroundColor: AppTheme.charcoal,
      elevation: 5,
      onPressed: () => Navigator.pushNamed(context, '/smart-waiter'),
      child: const Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(Icons.chat_bubble_outline_rounded, size: 27),
          Positioned(
            top: -6,
            right: -6,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppTheme.gold,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.auto_awesome, size: 17),
            ),
          ),
        ],
      ),
    );
  }
}

class WaiterPage extends StatefulWidget {
  const WaiterPage({super.key});
  @override
  State<WaiterPage> createState() => _WaiterPageState();
}

class _WaiterPageState extends State<WaiterPage> {
  final message = TextEditingController();
  final scroll = ScrollController();
  final last = GlobalKey();
  final feedback = GlobalKey<ScaffoldMessengerState>();
  WaiterConversation? conversation;
  bool advanced = false;
  bool get motion => !MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final chat = CustomerScope.of(context).chat;
    if (chat == conversation) return;
    conversation = chat;
    message.text = chat.draft;
    chat.addListener(_follow);
    _follow();
  }

  void _follow() {
    // A restaurant switch may reuse this route. Drop any old editor value
    // at the same time the controller clears the conversation.
    final chat = conversation!;
    if (chat.draft.isEmpty && chat.turns.isEmpty && !chat.busy) {
      if (message.text.isNotEmpty) message.clear();
      if (advanced) setState(() => advanced = false);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scroll.hasClients) return;
      final duration = motion
          ? const Duration(milliseconds: 220)
          : Duration.zero;
      if (last.currentContext != null) {
        Scrollable.ensureVisible(
          last.currentContext!,
          alignment: 0,
          duration: duration,
          curve: Curves.easeOut,
        );
      } else {
        scroll.jumpTo(0);
      }
    });
  }

  @override
  void dispose() {
    conversation?.removeListener(_follow);
    message.dispose();
    scroll.dispose();
    super.dispose();
  }

  void leave({bool cart = false, bool clear = false}) {
    final state = CustomerScope.of(context);
    if (clear) state.chat.clear();
    if (cart) state.selectTab(CustomerTab.cart);
    final navigator = Navigator.of(context);
    if (!navigator.canPop()) {
      navigator.pushReplacementNamed('/customer');
    } else if (cart) {
      navigator.popUntil((route) => route.isFirst);
    } else {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = CustomerScope.of(context);
    final chat = state.chat;
    final lang = chat.language;
    final t = lang.t;
    MenuCatalogue? live() =>
        state.failed || state.offline || state.loading ? null : state.catalogue;
    void send(String text) {
      if (text.trim().isEmpty || text.trim().length > 300 || chat.busy) return;
      FocusScope.of(context).unfocus();
      message.clear();
      chat.ask(text, state.repository, live);
    }

    Widget contents() => Column(
      children: [
        _header(state, chat),
        if (advanced)
          Expanded(
            child: PreferenceEditor(
              language: lang,
              initial: chat.preferences,
              onCancel: () => setState(() => advanced = false),
              onApply: live() == null
                  ? null
                  : (criteria) {
                      final menu = live();
                      if (menu == null) return;
                      setState(() => advanced = false);
                      chat.custom(criteria, menu);
                    },
            ),
          )
        else ...[
          Expanded(
            child: SingleChildScrollView(
              key: const ValueKey('waiter-results'),
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    children: [
                      for (final language in Language.values)
                        ChoiceChip(
                          showCheckmark: false,
                          label: Text(
                            ['English', 'اردو', 'Roman Urdu'][language.index],
                          ),
                          selected: language == lang,
                          onSelected: chat.busy
                              ? null
                              : (_) => setState(() => chat.language = language),
                        ),
                    ],
                  ),
                  ChatWelcome(
                    language: lang,
                    start: chat.turns.isEmpty && !chat.busy,
                    send: send,
                  ),
                  for (final turn in chat.turns)
                    ChatExchange(
                      key: ObjectKey(turn),
                      turn: turn,
                      language: lang,
                      menu: live(),
                      latest: !chat.busy && turn == chat.turns.last,
                      anchor: !chat.busy && turn == chat.turns.last
                          ? last
                          : null,
                      retry: () => send(turn.message),
                      more: () => send(
                        t('Discover more', 'مزید دکھائیں', 'Mazeed dikhao'),
                      ),
                    ),
                  if (chat.pending != null) ...[
                    Bubble(key: last, text: chat.pending!, user: true),
                    TypingBubble(language: lang),
                  ],
                ],
              ),
            ),
          ),
          if (live() == null)
            TextButton.icon(
              onPressed: state.loading ? null : state.load,
              icon: const Icon(Icons.refresh),
              label: Text(
                state.loading
                    ? t(
                        'Loading menu',
                        'مینو لوڈ ہو رہا ہے',
                        'Menu load ho raha hai',
                      )
                    : t(
                        'Live menu unavailable · Retry',
                        'مینو دستیاب نہیں · دوبارہ کوشش',
                        'Menu nahi mila · Dobara koshish',
                      ),
              ),
            ),
          _composer(chat, send),
        ],
      ],
    );
    final desktop = MediaQuery.sizeOf(context).width >= 760;
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomRight,
        child: Padding(
          padding: desktop ? const EdgeInsets.all(20) : EdgeInsets.zero,
          child: ConstrainedBox(
            constraints: desktop
                ? const BoxConstraints(maxWidth: 440, maxHeight: 740)
                : const BoxConstraints.expand(),
            child: Material(
              key: const ValueKey('waiter-panel'),
              elevation: desktop ? 16 : 0,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                side: desktop
                    ? const BorderSide(color: Color(0xff514532))
                    : BorderSide.none,
                borderRadius: BorderRadius.circular(desktop ? 24 : 0),
              ),
              child: Directionality(
                textDirection: lang == Language.urdu
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                child: ScaffoldMessenger(
                  key: feedback,
                  child: Scaffold(
                    backgroundColor: AppTheme.charcoal,
                    body: ListenableBuilder(
                      listenable: chat,
                      builder: (context, _) => contents(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(CustomerController state, WaiterConversation chat) {
    final t = chat.language.t;
    return Material(
      color: AppTheme.surface,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
        child: Row(
          children: [
            if (MediaQuery.sizeOf(context).width >= 370)
              const Padding(
                padding: EdgeInsetsDirectional.only(end: 8),
                child: Icon(Icons.auto_awesome, color: AppTheme.gold, size: 20),
              ),
            Expanded(
              child: Text(
                t('Smart AI Waiter', 'سمارٹ ویٹر', 'Smart AI Waiter'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            IconButton(
              key: const ValueKey('waiter-cart'),
              tooltip: t('View cart', 'کارٹ', 'Cart'),
              onPressed: () => leave(cart: true),
              icon: Badge(
                isLabelVisible: state.cart.quantity > 0,
                label: Text('${state.cart.quantity}'),
                backgroundColor: AppTheme.gold,
                textColor: AppTheme.charcoal,
                child: const Icon(Icons.shopping_bag_outlined),
              ),
            ),
            IconButton(
              tooltip: t('New conversation', 'نئی گفتگو', 'Nayi guftagu'),
              onPressed: () {
                setState(() => advanced = false);
                message.clear();
                chat.clear();
              },
              icon: const Icon(Icons.add_comment_outlined, size: 21),
            ),
            IconButton(
              tooltip: t('Minimize', 'چھوٹا کریں', 'Minimize'),
              onPressed: () => leave(),
              icon: const Icon(Icons.remove_rounded),
            ),
            IconButton(
              tooltip: t(
                'Close and clear chat',
                'گفتگو ختم کریں',
                'Chat band karein',
              ),
              onPressed: () => leave(clear: true),
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
      ),
    );
  }

  Widget _composer(WaiterConversation chat, ValueChanged<String> send) {
    final t = chat.language.t;
    return Material(
      color: AppTheme.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        child: Row(
          children: [
            IconButton(
              tooltip: t('Preferences', 'پسند', 'Pasand'),
              onPressed: chat.busy
                  ? null
                  : () {
                      FocusScope.of(context).unfocus();
                      setState(() => advanced = true);
                    },
              icon: const Icon(Icons.tune_rounded),
            ),
            Expanded(
              child: TextField(
                key: const ValueKey('waiter-input'),
                controller: message,
                maxLength: 300,
                minLines: 1,
                maxLines: 2,
                textInputAction: TextInputAction.send,
                onChanged: (s) {
                  // Cart feedback occupies the bottom edge of this panel.
                  // Clear it as soon as the diner starts their next message.
                  feedback.currentState?.removeCurrentSnackBar();
                  chat.draft = s;
                },
                onSubmitted: send,
                onTap: _follow,
                decoration: InputDecoration(
                  counterText: '',
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  hintText: t(
                    'Ask about the menu…',
                    'مینو کے بارے میں پوچھیں…',
                    'Menu ke baray mein poochain…',
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            IconButton.filled(
              key: const ValueKey('waiter-send'),
              tooltip: t('Send', 'بھیجیں', 'Bhejain'),
              onPressed: chat.busy ? null : () => send(message.text),
              icon: const Icon(Icons.arrow_upward_rounded),
            ),
          ],
        ),
      ),
    );
  }
}
