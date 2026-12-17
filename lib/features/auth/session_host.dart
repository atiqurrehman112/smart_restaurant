import '../smart_waiter/waiter_page.dart';
import '../management/staff_repository.dart';
import '../notifications/notification_controller.dart';
import '../notifications/notification_repository.dart';
import '../notifications/notification_pages.dart';
import '../orders/operational_order_page.dart';
import '../hospitality/hospitality_repository.dart';
import '../hospitality/assistance_page.dart';
import '../hospitality/review_pages.dart';
import '../hospitality/rewards_page.dart';
import '../hospitality/loyalty_management_page.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/config/firebase_environment.dart';
import '../../core/theme/app_theme.dart';
import '../management/management_shell.dart';
import '../management/staff_membership_gate.dart';
import '../tables/admin_tables_screen.dart';
import '../orders/checkout_controller.dart';
import '../orders/order_repository.dart';
import '../orders/commerce_scope.dart';
import '../orders/checkout_page.dart';
import '../orders/order_pages.dart';
import '../orders/attempt_store.dart';
import '../orders/attempt_store.dart'
    if (dart.library.js_interop) '../orders/attempt_store_web.dart'
    as attempts;
import '../catalog/data/menu_admin_repository.dart';
import '../catalog/screens/admin_menu_page.dart';
import '../tables/data/table_repository.dart';
import '../tables/pending_qr_store.dart'
    if (dart.library.js_interop) '../tables/pending_qr_store_web.dart'
    as pending;
import '../tables/qr_codec.dart';
import '../tables/table_scope.dart';
import '../tables/table_session_controller.dart';
import '../catalog/data/local_menu_repository.dart';
import '../catalog/data/menu_repository.dart';
import '../catalog/screens/food_details_screen.dart';
import '../catalog/widgets/food_widgets.dart';
import '../customer/customer_controller.dart';
import '../customer/customer_scope.dart';
import '../customer/customer_shell.dart';
import '../welcome/welcome_screen.dart';
import 'auth_controller.dart';
import 'auth_scope.dart';
import 'data/auth_repository.dart';
import 'models/auth_account.dart';
import 'screens/forgot_password_screen.dart';
import 'screens/login_screen.dart';
import 'screens/profile_recovery_screen.dart';
import 'screens/signup_screen.dart';
import 'screens/verification_screen.dart';
import 'widgets/auth_frame.dart';

class SessionHost extends StatefulWidget {
  const SessionHost({
    super.key,
    required this.createRepository,
    this.initialRoute = '/',
    this.createMenu,
    this.createTables,
    this.qrCodec,
    this.createStaff,
    this.createOrders,
    this.createAdminMenu,
    this.createAttempts,
    this.createNotifications,
    this.createHospitality,
  });
  final AuthRepository Function() createRepository;
  final String initialRoute;
  final MenuRepository Function()? createMenu;
  final TableRepository Function()? createTables;
  final TableQrCodec? qrCodec;
  final StaffRepository Function()? createStaff;
  final OrderRepository Function()? createOrders;
  final MenuAdminRepository Function()? createAdminMenu;
  final AttemptStore Function()? createAttempts;
  final NotificationRepository Function()? createNotifications;
  final HospitalityRepository Function()? createHospitality;
  @override
  State<SessionHost> createState() => _SessionHostState();
}

class _SessionHostState extends State<SessionHost> {
  late final AuthController _auth;
  late final CustomerController _customer;
  late final TableSessionController _tables;
  late final CheckoutController _checkout;
  late final NotificationController _notifications;
  late final HospitalityRepository? _hospitality;
  final _navigator = GlobalKey<NavigatorState>();
  @override
  void initState() {
    super.initState();
    _auth = AuthController(widget.createRepository());
    _hospitality = widget.createHospitality?.call();
    _customer = CustomerController(
      _auth,
      widget.createMenu?.call() ?? LocalMenuRepository(),
    );
    _tables = TableSessionController(
      auth: _auth,
      customer: _customer,
      codec:
          widget.qrCodec ??
          TableQrCodec(
            TableQrCodec.configuredBase,
            development: FirebaseEnvironment.configured.isEmulator,
          ),
      store: pending.createPendingQrStore(),
      repository: widget.createTables?.call(),
      initialReference: TableQrCodec.fromRoute(widget.initialRoute),
    );
    _checkout = CheckoutController(
      auth: _auth,
      customer: _customer,
      tables: _tables,
      repository: widget.createOrders?.call(),
      menuAdmin: widget.createAdminMenu?.call(),
      staff: widget.createStaff?.call(),
      store:
          widget.createAttempts?.call() ??
          (widget.createOrders == null
              ? MemoryAttemptStore()
              : attempts.createAttemptStore()),
    );
    _notifications = NotificationController(
      auth: _auth,
      repository: widget.createNotifications?.call(),
      staff: _checkout.staff,
    );
  }

  @override
  void dispose() {
    _notifications.dispose();
    _checkout.dispose();
    _tables.dispose();
    _customer.dispose();
    _auth.dispose();
    super.dispose();
  }

  Route<void> _route(RouteSettings settings) {
    final name = TableQrCodec.fromRoute(settings.name ?? '') != null
        ? '/customer'
        : settings.name;
    final (signedOut, requiredRole) = switch (name) {
      '/' => (const WelcomeScreen(), null),
      '/login' => (const LoginScreen(), null),
      '/signup' => (const SignupScreen(), null),
      '/forgot-password' => (const ForgotPasswordScreen(), null),
      '/customer' => (const LoginScreen(), AppRole.customer),
      '/smart-waiter' || '/food' => (const LoginScreen(), AppRole.customer),
      '/checkout' => (const LoginScreen(), AppRole.customer),
      '/orders' => (const LoginScreen(), AppRole.customer),
      '/incoming-orders' => (const LoginScreen(), AppRole.admin),
      '/order' => (const LoginScreen(), null),
      '/notifications' => (const LoginScreen(), null),
      '/assistance' ||
      '/review' ||
      '/rewards' => (const LoginScreen(), AppRole.customer),
      '/staff-assistance' || '/staff-loyalty' => (const LoginScreen(), null),
      '/operational-order' => (const LoginScreen(), null),
      '/manage-menu' => (const LoginScreen(), AppRole.admin),
      '/manage-tables' => (const LoginScreen(), AppRole.admin),
      '/admin' => (const LoginScreen(), AppRole.admin),
      '/waiter' => (const LoginScreen(), AppRole.waiter),
      '/kitchen' => (const LoginScreen(), AppRole.kitchen),
      _ => (const AccessDeniedScreen(), null),
    };
    if (name == '/smart-waiter') {
      return PageRouteBuilder<void>(
        settings: settings,
        opaque: false,
        barrierColor: Colors.black38,
        barrierDismissible: true,
        barrierLabel: 'Minimize chat',
        transitionDuration: const Duration(milliseconds: 160),
        pageBuilder: (_, _, _) => const SessionGate(
          signedOut: LoginScreen(),
          requiredRole: AppRole.customer,
          protectedContent: WaiterPage(),
        ),
        transitionsBuilder: (context, animation, _, child) =>
            MediaQuery.disableAnimationsOf(context)
            ? child
            : FadeTransition(opacity: animation, child: child),
      );
    }
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (context) => SessionGate(
        signedOut: signedOut,
        requiredRole: requiredRole,
        allowGuestSignup: settings.name == '/signup',
        protectedContent: switch (settings.name) {
          '/checkout' => const CheckoutPage(),
          '/orders' => const OrdersListPage(),
          '/incoming-orders' => const OrdersListPage(staff: true),
          '/order' =>
            settings.arguments is String
                ? OrderDetailsPage(id: settings.arguments! as String)
                : const AccessDeniedScreen(),
          '/notifications' => const NotificationCenterPage(),
          '/assistance' => AssistancePage(
            requestId: settings.arguments is String
                ? settings.arguments! as String
                : null,
          ),
          '/review' => ReviewPage(
            orderId: settings.arguments is String
                ? settings.arguments! as String
                : null,
          ),
          '/rewards' => RewardsPage(
            restaurantId: settings.arguments is String
                ? settings.arguments! as String
                : null,
          ),
          '/staff-assistance' => const AssistancePage(staff: true),
          '/staff-loyalty' => const LoyaltyManagementPage(embedded: false),
          '/operational-order' =>
            settings.arguments is String
                ? OperationalOrderPage(id: settings.arguments! as String)
                : const AccessDeniedScreen(),
          '/manage-menu' => const AdminMenuPage(),
          '/manage-tables' => const AdminTablesScreen(),
          _ => null,
        },
        customerContent: settings.name == '/food'
            ? settings.arguments is FoodDetailsArguments
                  ? FoodDetailsScreen(
                      arguments: settings.arguments! as FoodDetailsArguments,
                    )
                  : const AccessDeniedScreen()
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return HospitalityScope(
      repository: _hospitality,
      child: NotificationScope(
        controller: _notifications,
        child: AuthScope(
          controller: _auth,
          child: CommerceScope(
            controller: _checkout,
            child: TableScope(
              controller: _tables,
              child: CustomerScope(
                controller: _customer,
                child: Column(
                  children: [
                    if (FirebaseEnvironment.configured.isEmulator)
                      const Material(
                        color: AppTheme.surface,
                        child: SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: EdgeInsets.all(8),
                            child: Center(
                              child: Text(
                                'LOCAL EMULATORS · demo-smart-restaurant',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppTheme.gold,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ForegroundNotificationBanner(
                      onOpen: (item) {
                        final account = _auth.account;
                        if (account?.hasAccess != true) return;
                        _notifications.dismiss();
                        _navigator.currentState?.pushNamed(
                          notificationRoute(account!.role, item),
                          arguments: item.targetType == 'order'
                              ? item.orderId
                              : item.targetType == 'assistance'
                              ? item.targetId
                              : item.restaurantId,
                        );
                      },
                    ),
                    Expanded(
                      child: Listener(
                        onPointerDown: (_) => _tables.userInput(),
                        onPointerSignal: (_) => _tables.userInput(),
                        child: Focus(
                          canRequestFocus: false,
                          onKeyEvent: (_, event) {
                            _tables.userInput();
                            return KeyEventResult.ignored;
                          },
                          child: Navigator(
                            key: _navigator,
                            initialRoute: widget.initialRoute,
                            onGenerateInitialRoutes: (navigator, name) => [
                              _route(RouteSettings(name: name)),
                            ],
                            onGenerateRoute: _route,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SessionGate extends StatelessWidget {
  const SessionGate({
    super.key,
    required this.signedOut,
    this.requiredRole,
    this.allowGuestSignup = false,
    this.customerContent,
    this.protectedContent,
  });
  final Widget signedOut;
  final AppRole? requiredRole;
  final bool allowGuestSignup;
  final Widget? customerContent;
  final Widget? protectedContent;

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    if (auth.restoring) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(semanticsLabel: 'Restoring session'),
        ),
      );
    }
    if (auth.sessionFailed) {
      return AuthFrame(
        title: 'Session unavailable.',
        description: 'We could not restore your session safely.',
        child: Column(
          children: [
            SubmitButton(
              label: 'Retry session',
              onPressed: auth.refreshSession,
            ),
            TextButton(
              onPressed: auth.busy ? null : auth.signOut,
              child: const Text('Log out'),
            ),
          ],
        ),
      );
    }
    final account = auth.account;
    if (account == null) return signedOut;
    if (account.isAnonymous && allowGuestSignup) return signedOut;
    if (!account.isAnonymous && !account.emailVerified) {
      return const VerificationScreen();
    }
    if (!account.hasAccess ||
        (requiredRole != null && requiredRole != account.role)) {
      return const AccessDeniedScreen();
    }
    if (auth.profileFailed) return const ProfileRecoveryScreen();
    if (protectedContent != null) {
      return KeyedSubtree(
        key: ValueKey('${account.uid}-${account.role}-${account.restaurantId}'),
        child: account.role == AppRole.customer
            ? protectedContent!
            : StaffMembershipGate(child: protectedContent!),
      );
    }
    if (account.role == AppRole.customer) {
      return KeyedSubtree(
        key: ValueKey(account.uid),
        child: customerContent ?? const CustomerShell(),
      );
    }
    return StaffMembershipGate(
      key: ValueKey('${account.uid}-${account.role}-${account.restaurantId}'),
      child: ManagementShell(role: account.role!),
    );
  }
}

class AccessDeniedScreen extends StatelessWidget {
  const AccessDeniedScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    return AuthFrame(
      title: 'Access unavailable.',
      description: 'This route requires an authorized, verified account with the correct restaurant assignment.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton(
            onPressed: () =>
                Navigator.of(context)
                    .pushNamedAndRemoveUntil('/', (_) => false),
            child: const Text('Open my home'),
          ),
          TextButton(
            onPressed: auth.busy ? null : auth.refreshSession,
            child: const Text('Refresh access'),
          ),
          TextButton(
            onPressed: auth.busy ? null : auth.signOut,
            child: const Text('Log out'),
          ),
        ],
      ),
    );
  }
}
