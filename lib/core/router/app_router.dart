// lib/core/router/app_router.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/onboarding/presentation/screens/splash_screen.dart';
import '../../features/onboarding/presentation/screens/welcome_screen.dart';
import '../../features/onboarding/presentation/screens/business_profile_setup_screen.dart';
import '../../features/home/presentation/screens/main_shell_screen.dart';
import '../../features/home/presentation/screens/dashboard_screen.dart';
import '../../features/customers/presentation/screens/customers_list_screen.dart';
import '../../features/customers/presentation/screens/customer_form_screen.dart';
import '../../features/customers/presentation/screens/customer_detail_screen.dart';
import '../../features/products/presentation/screens/products_list_screen.dart';
import '../../features/products/presentation/screens/product_form_screen.dart';
import '../../features/invoices/presentation/screens/invoice_form_screen.dart';
import '../../features/invoices/presentation/screens/invoice_detail_screen.dart';
import '../../features/quotations/presentation/screens/quotation_form_screen.dart';
import '../../features/quotations/presentation/screens/quotation_detail_screen.dart';
import '../../features/payments/presentation/screens/payments_list_screen.dart';
import '../../features/payments/presentation/screens/payment_form_screen.dart';
import '../../features/receipts/presentation/screens/receipts_list_screen.dart';
import '../../features/receipts/presentation/screens/receipt_detail_screen.dart';
import '../../features/documents/presentation/screens/documents_hub_screen.dart';
import '../../features/reports/presentation/screens/reports_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/settings/presentation/screens/business_profile_screen.dart';
import '../../features/signatures/presentation/screens/signature_pad_screen.dart';
import '../../features/settings/presentation/screens/backup_restore_screen.dart';
import '../../features/create/presentation/screens/create_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    debugLogDiagnostics: false,
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(path: '/welcome', builder: (_, __) => const WelcomeScreen()),
      GoRoute(
        path: '/onboarding/business-profile',
        builder: (_, state) {
          final isEdit = state.uri.queryParameters['edit'] == 'true';
          return BusinessProfileSetupScreen(isEdit: isEdit);
        },
      ),
      ShellRoute(
        builder: (context, state, child) => MainShellScreen(child: child),
        routes: [
          GoRoute(path: '/create', builder: (_, __) => const CreateScreen()),
          GoRoute(
            path: '/home',
            builder: (_, __) => const DashboardScreen(),
            routes: [
              GoRoute(path: 'customers', builder: (_, __) => const CustomersListScreen()),
              GoRoute(
                path: 'customers/new',
                builder: (_, __) => const CustomerFormScreen(),
              ),
              GoRoute(
                path: 'customers/:id',
                builder: (_, s) => CustomerDetailScreen(customerId: int.parse(s.pathParameters['id']!)),
              ),
              GoRoute(
                path: 'customers/:id/edit',
                builder: (_, s) => CustomerFormScreen(customerId: int.parse(s.pathParameters['id']!)),
              ),
              GoRoute(path: 'products', builder: (_, __) => const ProductsListScreen()),
              GoRoute(path: 'products/new', builder: (_, __) => const ProductFormScreen()),
              GoRoute(
                path: 'products/:id/edit',
                builder: (_, s) => ProductFormScreen(productId: int.parse(s.pathParameters['id']!)),
              ),
              GoRoute(path: 'payments', builder: (_, __) => const PaymentsListScreen()),
              GoRoute(
                path: 'payments/new',
                builder: (_, s) {
                  final invoiceId = s.uri.queryParameters['invoiceId'];
                  return PaymentFormScreen(
                    invoiceId: invoiceId != null ? int.tryParse(invoiceId) : null,
                  );
                },
              ),
              GoRoute(path: 'receipts', builder: (_, __) => const ReceiptsListScreen()),
              GoRoute(
                path: 'receipts/:id',
                builder: (_, s) => ReceiptDetailScreen(receiptId: int.parse(s.pathParameters['id']!)),
              ),
              GoRoute(path: 'reports', builder: (_, __) => const ReportsScreen()),
              GoRoute(
                path: 'signature',
                builder: (_, s) {
                  final existing = s.uri.queryParameters['existing'];
                  return SignaturePadScreen(existingPath: existing);
                },
              ),
            ],
          ),
          GoRoute(
            path: '/documents',
            builder: (_, __) => const DocumentsHubScreen(),
            routes: [
              GoRoute(path: 'invoices/new', builder: (_, __) => const InvoiceFormScreen()),
              GoRoute(
                path: 'invoices/:id',
                builder: (_, s) => InvoiceDetailScreen(invoiceId: int.parse(s.pathParameters['id']!)),
              ),
              GoRoute(
                path: 'invoices/:id/edit',
                builder: (_, s) => InvoiceFormScreen(invoiceId: int.parse(s.pathParameters['id']!)),
              ),
              GoRoute(path: 'quotations/new', builder: (_, __) => const QuotationFormScreen()),
              GoRoute(
                path: 'quotations/:id',
                builder: (_, s) => QuotationDetailScreen(quotationId: int.parse(s.pathParameters['id']!)),
              ),
              GoRoute(
                path: 'quotations/:id/edit',
                builder: (_, s) => QuotationFormScreen(quotationId: int.parse(s.pathParameters['id']!)),
              ),
            ],
          ),
          GoRoute(
            path: '/settings',
            builder: (_, __) => const SettingsScreen(),
            routes: [
              GoRoute(path: 'business-profile', builder: (_, __) => const BusinessProfileScreen()),
              GoRoute(path: 'backup-restore', builder: (_, __) => const BackupRestoreScreen()),
            ],
          ),
        ],
      ),
    ],
  );
});
