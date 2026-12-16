// import 'dart:convert';
// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:go_router/go_router.dart';
// import 'package:drift/drift.dart' hide Column;
// import '../../../../core/database/app_database.dart';
// import '../../../../core/database/database_provider.dart';
// import '../../../../core/theme/app_colors.dart';
// import '../../../../core/theme/app_text_styles.dart';
// import '../../../../core/utils/currency_formatter.dart';
// import '../../../../core/utils/date_formatter.dart';
// import '../../../../core/widgets/empty_state.dart';
// import '../../../../core/widgets/status_badge.dart';
// import '../../../../shared/enums/document_status.dart';

// enum _DocType { all, invoices, quotations, receipts }

// final _hubInvoicesProvider = StreamProvider<List<Invoice>>((ref) {
//   final db = ref.watch(databaseProvider);
//   return (db.select(db.invoices)
//         ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
//       .watch();
// });

// final _hubQuotationsProvider = StreamProvider<List<Quotation>>((ref) {
//   final db = ref.watch(databaseProvider);
//   return (db.select(db.quotations)
//         ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
//       .watch();
// });

// final _hubReceiptsProvider = StreamProvider<List<Receipt>>((ref) {
//   final db = ref.watch(databaseProvider);
//   return (db.select(db.receipts)
//         ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
//       .watch();
// });

// final _hubCustomersProvider = StreamProvider<Map<int, String>>((ref) {
//   final db = ref.watch(databaseProvider);
//   return db.select(db.customers).watch().map(
//         (list) => {for (final c in list) c.id: c.name},
//       );
// });

// class DocumentsHubScreen extends ConsumerStatefulWidget {
//   const DocumentsHubScreen({super.key});
//   @override
//   ConsumerState<DocumentsHubScreen> createState() => _DocumentsHubScreenState();
// }

// class _DocumentsHubScreenState extends ConsumerState<DocumentsHubScreen> {
//   _DocType _filter = _DocType.all;
//   DocumentStatus? _statusFilter;
//   String _search = '';

//   static const _statusOptions = <DocumentStatus>[
//     DocumentStatus.draft,
//     DocumentStatus.unpaid,
//     DocumentStatus.partiallyPaid,
//     DocumentStatus.overdue,
//     DocumentStatus.paid,
//     DocumentStatus.sent,
//     DocumentStatus.accepted,
//     DocumentStatus.converted,
//   ];

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(
//         title: const Text('Documents'),
//         bottom: PreferredSize(
//           preferredSize: const Size.fromHeight(48),
//           child: SingleChildScrollView(
//             scrollDirection: Axis.horizontal,
//             padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
//             child: Row(
//               children: _DocType.values
//                   .map((t) => Padding(
//                         padding: const EdgeInsets.only(right: 8),
//                         child: ChoiceChip(
//                           label: Text(_label(t),
//                               style: const TextStyle(fontSize: 12)),
//                           selected: _filter == t,
//                           onSelected: (_) => setState(() => _filter = t),
//                         ),
//                       ))
//                   .toList(),
//             ),
//           ),
//         ),
//       ),
//       body: Column(
//         children: [
//           Padding(
//             padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
//             child: Row(
//               children: [
//                 Expanded(
//                   child: TextField(
//                     decoration: const InputDecoration(
//                         hintText: 'Search by number or customer...',
//                         prefixIcon: Icon(Icons.search, size: 20),
//                         contentPadding: EdgeInsets.symmetric(vertical: 10)),
//                     onChanged: (v) =>
//                         setState(() => _search = v.trim().toLowerCase()),
//                   ),
//                 ),
//                 const SizedBox(width: 8),
//                 PopupMenuButton<DocumentStatus?>(
//                   tooltip: 'Filter by status',
//                   initialValue: _statusFilter,
//                   onSelected: (v) => setState(() => _statusFilter = v),
//                   child: Container(
//                     padding: const EdgeInsets.symmetric(
//                         horizontal: 10, vertical: 10),
//                     decoration: BoxDecoration(
//                       border: Border.all(
//                           color: _statusFilter != null
//                               ? AppColors.duskBlue
//                               : Theme.of(context).dividerColor),
//                       borderRadius: BorderRadius.circular(8),
//                       color: _statusFilter != null
//                           ? AppColors.duskBlue.withAlpha(25)
//                           : Theme.of(context).inputDecorationTheme.fillColor,
//                     ),
//                     child: Row(
//                       mainAxisSize: MainAxisSize.min,
//                       children: [
//                         Icon(
//                           Icons.filter_list,
//                           size: 18,
//                           color: _statusFilter != null
//                               ? AppColors.duskBlue
//                               : AppColors.muted(context),
//                         ),
//                         if (_statusFilter != null) ...[
//                           const SizedBox(width: 4),
//                           Text(
//                             _statusFilter!.displayName,
//                             style: const TextStyle(
//                                 fontSize: 12,
//                                 fontWeight: FontWeight.w600,
//                                 color: AppColors.duskBlue),
//                           ),
//                         ],
//                       ],
//                     ),
//                   ),
//                   itemBuilder: (_) => [
//                     const PopupMenuItem<DocumentStatus?>(
//                       value: null,
//                       child: Text('All Statuses'),
//                     ),
//                     ..._statusOptions.map((s) => PopupMenuItem<DocumentStatus?>(
//                           value: s,
//                           child: Text(s.displayName),
//                         )),
//                   ],
//                 ),
//               ],
//             ),
//           ),
//           Expanded(
//               child: _DocumentsList(
//             filter: _filter,
//             statusFilter: _statusFilter,
//             search: _search,
//           )),
//         ],
//       ),
//       floatingActionButton: FloatingActionButton(
//         onPressed: () => _showCreateMenu(context),
//         child: const Icon(Icons.add),
//       ),
//     );
//   }

//   String _label(_DocType t) {
//     switch (t) {
//       case _DocType.all:
//         return 'All';
//       case _DocType.invoices:
//         return 'Invoices';
//       case _DocType.quotations:
//         return 'Quotations';
//       case _DocType.receipts:
//         return 'Receipts';
//     }
//   }

//   void _showCreateMenu(BuildContext context) {
//     showModalBottomSheet<void>(
//       context: context,
//       builder: (ctx) => SafeArea(
//         child: Column(mainAxisSize: MainAxisSize.min, children: [
//           ListTile(
//               leading: const Icon(Icons.receipt_long_outlined),
//               title: const Text('New Invoice'),
//               onTap: () {
//                 Navigator.of(ctx).pop();
//                 context.go('/documents/invoices/new');
//               }),
//           ListTile(
//               leading: const Icon(Icons.description_outlined),
//               title: const Text('New Quotation'),
//               onTap: () {
//                 Navigator.of(ctx).pop();
//                 context.go('/documents/quotations/new');
//               }),
//           ListTile(
//               leading: const Icon(Icons.receipt_outlined),
//               title: const Text('New Receipt / Payment'),
//               onTap: () {
//                 Navigator.of(ctx).pop();
//                 context.go('/home/payments/new');
//               }),
//           const Divider(height: 1),
//           ListTile(
//               leading: const Icon(Icons.close),
//               title: const Text('Cancel'),
//               onTap: () => Navigator.of(ctx).pop()),
//         ]),
//       ),
//     );
//   }
// }

// class _DocumentsList extends ConsumerWidget {
//   const _DocumentsList({
//     required this.filter,
//     required this.statusFilter,
//     required this.search,
//   });
//   final _DocType filter;
//   final DocumentStatus? statusFilter;
//   final String search;

//   static String? _customerNameFromSnapshot(String? snapshot) {
//     if (snapshot == null || snapshot.isEmpty) return null;
//     try {
//       final m = jsonDecode(snapshot) as Map<String, dynamic>;
//       return m['name'] as String?;
//     } catch (_) {
//       return null;
//     }
//   }

//   @override
//   Widget build(BuildContext context, WidgetRef ref) {
//     final invoicesAsync = ref.watch(_hubInvoicesProvider);
//     final quotationsAsync = ref.watch(_hubQuotationsProvider);
//     final receiptsAsync = ref.watch(_hubReceiptsProvider);
//     final customersMap = ref.watch(_hubCustomersProvider).valueOrNull ?? {};

//     if (invoicesAsync.isLoading ||
//         quotationsAsync.isLoading ||
//         receiptsAsync.isLoading) {
//       return const Center(child: CircularProgressIndicator());
//     }

//     final invoices = (filter == _DocType.all || filter == _DocType.invoices)
//         ? (invoicesAsync.valueOrNull ?? [])
//         : <Invoice>[];
//     final quotations =
//         (filter == _DocType.all || filter == _DocType.quotations)
//             ? (quotationsAsync.valueOrNull ?? [])
//             : <Quotation>[];
//     final receipts = (filter == _DocType.all || filter == _DocType.receipts)
//         ? (receiptsAsync.valueOrNull ?? [])
//         : <Receipt>[];

//     final items = <_DocItem>[];
//     for (final inv in invoices) {
//       final cname =
//           (inv.customerId != null ? customersMap[inv.customerId] : null) ??
//               _customerNameFromSnapshot(inv.customerSnapshot);
//       final item = _DocItem.invoice(inv, customerName: cname);
//       if (statusFilter != null && item.status != statusFilter) continue;
//       if (search.isEmpty ||
//           inv.invoiceNumber.toLowerCase().contains(search) ||
//           (cname?.toLowerCase().contains(search) ?? false)) {
//         items.add(item);
//       }
//     }
//     for (final q in quotations) {
//       final cname =
//           (q.customerId != null ? customersMap[q.customerId] : null) ??
//               _customerNameFromSnapshot(q.customerSnapshot);
//       final item = _DocItem.quotation(q, customerName: cname);
//       if (statusFilter != null && item.status != statusFilter) continue;
//       if (search.isEmpty ||
//           q.quotationNumber.toLowerCase().contains(search) ||
//           (cname?.toLowerCase().contains(search) ?? false)) {
//         items.add(item);
//       }
//     }
//     for (final r in receipts) {
//       final cname = r.customerId != null ? customersMap[r.customerId] : null;
//       final item = _DocItem.receipt(r, customerName: cname);
//       if (statusFilter != null && item.status != statusFilter) continue;
//       if (search.isEmpty ||
//           r.receiptNumber.toLowerCase().contains(search) ||
//           (cname?.toLowerCase().contains(search) ?? false)) {
//         items.add(item);
//       }
//     }

//     items.sort((a, b) => b.date.compareTo(a.date));

//     if (items.isEmpty) {
//       return EmptyState(
//         icon: Icons.folder_outlined,
//         title: 'No documents found',
//         subtitle: (search.isEmpty && statusFilter == null)
//             ? 'Create your first invoice, quotation, or receipt'
//             : 'Try clearing your search or status filter',
//       );
//     }

//     return ListView.separated(
//       itemCount: items.length,
//       separatorBuilder: (_, __) => const Divider(height: 1),
//       itemBuilder: (_, i) {
//         final item = items[i];
//         return ListTile(
//           onTap: () => context.go(item.route),
//           leading: Container(
//             width: 36,
//             height: 36,
//             decoration: BoxDecoration(
//                 color: item.accentColor(context).withAlpha(30),
//                 borderRadius: BorderRadius.circular(8)),
//             child: Icon(item.icon, size: 18, color: item.accentColor(context)),
//           ),
//           title: Row(children: [
//             Expanded(
//                 child: Text(item.number,
//                     style: const TextStyle(
//                         fontWeight: FontWeight.w600, fontSize: 14))),
//             StatusBadge(status: item.status),
//           ]),
//           subtitle: Text(
//             [
//               item.kindLabel,
//               if (item.customerName != null) item.customerName!,
//               DateFormatter.display(item.date),
//             ].join(' • '),
//             maxLines: 1,
//             overflow: TextOverflow.ellipsis,
//             style: TextStyle(fontSize: 11, color: AppColors.muted(context)),
//           ),
//           trailing: Text(
//               CurrencyFormatter.format(item.total, symbol: item.symbol),
//               style: AppTextStyles.moneySmall),
//         );
//       },
//     );
//   }
// }

// enum _DocKind { invoice, quotation, receipt }

// class _DocItem {
//   final int id;
//   final String number;
//   final String? customerName;
//   final DateTime date;
//   final int total;
//   final String symbol;
//   final DocumentStatus status;
//   final _DocKind kind;

//   const _DocItem({
//     required this.id,
//     required this.number,
//     this.customerName,
//     required this.date,
//     required this.total,
//     required this.symbol,
//     required this.status,
//     required this.kind,
//   });

//   String get route {
//     switch (kind) {
//       case _DocKind.invoice:
//         return '/documents/invoices/$id';
//       case _DocKind.quotation:
//         return '/documents/quotations/$id';
//       case _DocKind.receipt:
//         return '/home/receipts/$id';
//     }
//   }

//   String get kindLabel {
//     switch (kind) {
//       case _DocKind.invoice:
//         return 'Invoice';
//       case _DocKind.quotation:
//         return 'Quotation';
//       case _DocKind.receipt:
//         return 'Receipt';
//     }
//   }

//   IconData get icon {
//     switch (kind) {
//       case _DocKind.invoice:
//         return Icons.receipt_long_outlined;
//       case _DocKind.quotation:
//         return Icons.description_outlined;
//       case _DocKind.receipt:
//         return Icons.receipt_outlined;
//     }
//   }

//   // Color get accentColor {
//   //   switch (kind) {
//   //     case _DocKind.invoice:
//   //       return AppColors.duskBlue;
//   //     case _DocKind.quotation:
//   //       return AppColors.muted(context);
//   //     case _DocKind.receipt:
//   //       return AppColors.success;
//   //   }
//   // }
//   Color accentColor(BuildContext context) {
//   switch (kind) {
//     case _DocKind.invoice:
//       return AppColors.duskBlue;
//     case _DocKind.quotation:
//       return AppColors.muted(context);
//     case _DocKind.receipt:
//       return AppColors.success;
//   }
// }

//   factory _DocItem.invoice(Invoice inv, {String? customerName}) => _DocItem(
//         id: inv.id,
//         number: inv.invoiceNumber,
//         customerName: customerName,
//         date: inv.issueDate,
//         total: inv.totalMinor,
//         symbol: inv.currencySymbol,
//         status: DocumentStatus.effectiveInvoiceStatus(
//           storedStatus: inv.status,
//           dueDate: inv.dueDate,
//         ),
//         kind: _DocKind.invoice,
//       );

//   factory _DocItem.quotation(Quotation q, {String? customerName}) => _DocItem(
//         id: q.id,
//         number: q.quotationNumber,
//         customerName: customerName,
//         date: q.issueDate,
//         total: q.totalMinor,
//         symbol: q.currencySymbol,
//         status: DocumentStatus.fromString(q.status),
//         kind: _DocKind.quotation,
//       );

//   factory _DocItem.receipt(Receipt r, {String? customerName}) => _DocItem(
//         id: r.id,
//         number: r.receiptNumber,
//         customerName: customerName,
//         date: r.receiptDate,
//         total: r.amountMinor,
//         symbol: 'Rs.',
//         status: DocumentStatus.paid,
//         kind: _DocKind.receipt,
//       );
// }





import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/drift.dart' hide Column;
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/enums/document_status.dart';

enum _DocType { all, invoices, quotations, receipts }

final _hubInvoicesProvider = StreamProvider<List<Invoice>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.invoices)
        ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
      .watch();
});

final _hubQuotationsProvider = StreamProvider<List<Quotation>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.quotations)
        ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
      .watch();
});

final _hubReceiptsProvider = StreamProvider<List<Receipt>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.receipts)
        ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
      .watch();
});

final _hubCustomersProvider = StreamProvider<Map<int, String>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.customers).watch().map(
        (list) => {for (final c in list) c.id: c.name},
      );
});

class DocumentsHubScreen extends ConsumerStatefulWidget {
  const DocumentsHubScreen({super.key});
  @override
  ConsumerState<DocumentsHubScreen> createState() => _DocumentsHubScreenState();
}

class _DocumentsHubScreenState extends ConsumerState<DocumentsHubScreen> {
  _DocType _filter = _DocType.all;
  DocumentStatus? _statusFilter;
  String _search = '';

  static const _statusOptions = <DocumentStatus>[
    DocumentStatus.draft,
    DocumentStatus.unpaid,
    DocumentStatus.partiallyPaid,
    DocumentStatus.overdue,
    DocumentStatus.paid,
    DocumentStatus.sent,
    DocumentStatus.accepted,
    DocumentStatus.converted,
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Documents'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: _DocType.values
                  .map((t) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(
                            _label(t),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _filter == t
                                  ? Colors.white
                                  : AppColors.inkBlack,
                            ),
                          ),
                          selected: _filter == t,
                          onSelected: (_) => setState(() => _filter = t),
                          showCheckmark: false,
                          backgroundColor: Colors.white,
                          selectedColor: AppColors.inkBlack,
                          side: BorderSide(
                            color: _filter == t
                                ? AppColors.inkBlack
                                : AppColors.lightDivider,
                          ),
                        ),
                      ))
                  .toList(),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(
                        hintText: 'Search by number or customer...',
                        prefixIcon: Icon(Icons.search, size: 20),
                        contentPadding: EdgeInsets.symmetric(vertical: 10)),
                    onChanged: (v) =>
                        setState(() => _search = v.trim().toLowerCase()),
                  ),
                ),
                const SizedBox(width: 8),
                PopupMenuButton<DocumentStatus?>(
                  tooltip: 'Filter by status',
                  initialValue: _statusFilter,
                  onSelected: (v) => setState(() => _statusFilter = v),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 10),
                    decoration: BoxDecoration(
                      border: Border.all(
                          color: _statusFilter != null
                              ? AppColors.duskBlue
                              : Theme.of(context).dividerColor),
                      borderRadius: BorderRadius.circular(8),
                      color: _statusFilter != null
                          ? AppColors.duskBlue.withAlpha(25)
                          : Theme.of(context).inputDecorationTheme.fillColor,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.filter_list,
                          size: 18,
                          color: _statusFilter != null
                              ? AppColors.duskBlue
                              : AppColors.muted(context),
                        ),
                        if (_statusFilter != null) ...[
                          const SizedBox(width: 4),
                          Text(
                            _statusFilter!.displayName,
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.duskBlue),
                          ),
                        ],
                      ],
                    ),
                  ),
                  itemBuilder: (_) => [
                    const PopupMenuItem<DocumentStatus?>(
                      value: null,
                      child: Text('All Statuses'),
                    ),
                    ..._statusOptions.map((s) => PopupMenuItem<DocumentStatus?>(
                          value: s,
                          child: Text(s.displayName),
                        )),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
              child: _DocumentsList(
            filter: _filter,
            statusFilter: _statusFilter,
            search: _search,
          )),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showCreateMenu(context),
        child: const Icon(Icons.add),
      ),
    );
  }

  String _label(_DocType t) {
    switch (t) {
      case _DocType.all:
        return 'All';
      case _DocType.invoices:
        return 'Invoices';
      case _DocType.quotations:
        return 'Quotations';
      case _DocType.receipts:
        return 'Receipts';
    }
  }

  void _showCreateMenu(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: const Text('New Invoice'),
              onTap: () {
                Navigator.of(ctx).pop();
                context.go('/documents/invoices/new');
              }),
          ListTile(
              leading: const Icon(Icons.description_outlined),
              title: const Text('New Quotation'),
              onTap: () {
                Navigator.of(ctx).pop();
                context.go('/documents/quotations/new');
              }),
          ListTile(
              leading: const Icon(Icons.receipt_outlined),
              title: const Text('New Receipt / Payment'),
              onTap: () {
                Navigator.of(ctx).pop();
                context.go('/home/payments/new');
              }),
          const Divider(height: 1),
          ListTile(
              leading: const Icon(Icons.close),
              title: const Text('Cancel'),
              onTap: () => Navigator.of(ctx).pop()),
        ]),
      ),
    );
  }
}

class _DocumentsList extends ConsumerWidget {
  const _DocumentsList({
    required this.filter,
    required this.statusFilter,
    required this.search,
  });
  final _DocType filter;
  final DocumentStatus? statusFilter;
  final String search;

  static String? _customerNameFromSnapshot(String? snapshot) {
    if (snapshot == null || snapshot.isEmpty) return null;
    try {
      final m = jsonDecode(snapshot) as Map<String, dynamic>;
      return m['name'] as String?;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invoicesAsync = ref.watch(_hubInvoicesProvider);
    final quotationsAsync = ref.watch(_hubQuotationsProvider);
    final receiptsAsync = ref.watch(_hubReceiptsProvider);
    final customersMap = ref.watch(_hubCustomersProvider).valueOrNull ?? {};

    if (invoicesAsync.isLoading ||
        quotationsAsync.isLoading ||
        receiptsAsync.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final invoices = (filter == _DocType.all || filter == _DocType.invoices)
        ? (invoicesAsync.valueOrNull ?? [])
        : <Invoice>[];
    final quotations =
        (filter == _DocType.all || filter == _DocType.quotations)
            ? (quotationsAsync.valueOrNull ?? [])
            : <Quotation>[];
    final receipts = (filter == _DocType.all || filter == _DocType.receipts)
        ? (receiptsAsync.valueOrNull ?? [])
        : <Receipt>[];

    final items = <_DocItem>[];
    for (final inv in invoices) {
      final cname =
          (inv.customerId != null ? customersMap[inv.customerId] : null) ??
              _customerNameFromSnapshot(inv.customerSnapshot);
      final item = _DocItem.invoice(inv, customerName: cname);
      if (statusFilter != null && item.status != statusFilter) continue;
      if (search.isEmpty ||
          inv.invoiceNumber.toLowerCase().contains(search) ||
          (cname?.toLowerCase().contains(search) ?? false)) {
        items.add(item);
      }
    }
    for (final q in quotations) {
      final cname =
          (q.customerId != null ? customersMap[q.customerId] : null) ??
              _customerNameFromSnapshot(q.customerSnapshot);
      final item = _DocItem.quotation(q, customerName: cname);
      if (statusFilter != null && item.status != statusFilter) continue;
      if (search.isEmpty ||
          q.quotationNumber.toLowerCase().contains(search) ||
          (cname?.toLowerCase().contains(search) ?? false)) {
        items.add(item);
      }
    }
    for (final r in receipts) {
      final cname = r.customerId != null ? customersMap[r.customerId] : null;
      final item = _DocItem.receipt(r, customerName: cname);
      if (statusFilter != null && item.status != statusFilter) continue;
      if (search.isEmpty ||
          r.receiptNumber.toLowerCase().contains(search) ||
          (cname?.toLowerCase().contains(search) ?? false)) {
        items.add(item);
      }
    }

    items.sort((a, b) => b.date.compareTo(a.date));

    if (items.isEmpty) {
      return EmptyState(
        icon: Icons.folder_outlined,
        title: 'No documents found',
        subtitle: (search.isEmpty && statusFilter == null)
            ? 'Create your first invoice, quotation, or receipt'
            : 'Try clearing your search or status filter',
      );
    }

    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final item = items[i];
        return ListTile(
          onTap: () => context.go(item.route),
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
                color: item.accentColor(context).withAlpha(30),
                borderRadius: BorderRadius.circular(8)),
            child: Icon(item.icon, size: 18, color: item.accentColor(context)),
          ),
          title: Row(children: [
            Expanded(
                child: Text(item.number,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14))),
            StatusBadge(status: item.status),
          ]),
          subtitle: Text(
            [
              item.kindLabel,
              if (item.customerName != null) item.customerName!,
              DateFormatter.display(item.date),
            ].join(' • '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: AppColors.muted(context)),
          ),
          trailing: Text(
              CurrencyFormatter.format(item.total, symbol: item.symbol),
              style: AppTextStyles.moneySmall),
        );
      },
    );
  }
}

enum _DocKind { invoice, quotation, receipt }

class _DocItem {
  final int id;
  final String number;
  final String? customerName;
  final DateTime date;
  final int total;
  final String symbol;
  final DocumentStatus status;
  final _DocKind kind;

  const _DocItem({
    required this.id,
    required this.number,
    this.customerName,
    required this.date,
    required this.total,
    required this.symbol,
    required this.status,
    required this.kind,
  });

  String get route {
    switch (kind) {
      case _DocKind.invoice:
        return '/documents/invoices/$id';
      case _DocKind.quotation:
        return '/documents/quotations/$id';
      case _DocKind.receipt:
        return '/home/receipts/$id';
    }
  }

  String get kindLabel {
    switch (kind) {
      case _DocKind.invoice:
        return 'Invoice';
      case _DocKind.quotation:
        return 'Quotation';
      case _DocKind.receipt:
        return 'Receipt';
    }
  }

  IconData get icon {
    switch (kind) {
      case _DocKind.invoice:
        return Icons.receipt_long_outlined;
      case _DocKind.quotation:
        return Icons.description_outlined;
      case _DocKind.receipt:
        return Icons.receipt_outlined;
    }
  }

  // Needs BuildContext because AppColors.muted(context) is theme-aware.
  Color accentColor(BuildContext context) {
    switch (kind) {
      case _DocKind.invoice:
        return AppColors.duskBlue;
      case _DocKind.quotation:
        return AppColors.muted(context);
      case _DocKind.receipt:
        return AppColors.success;
    }
  }

  factory _DocItem.invoice(Invoice inv, {String? customerName}) => _DocItem(
        id: inv.id,
        number: inv.invoiceNumber,
        customerName: customerName,
        date: inv.issueDate,
        total: inv.totalMinor,
        symbol: inv.currencySymbol,
        status: DocumentStatus.effectiveInvoiceStatus(
          storedStatus: inv.status,
          dueDate: inv.dueDate,
        ),
        kind: _DocKind.invoice,
      );

  factory _DocItem.quotation(Quotation q, {String? customerName}) => _DocItem(
        id: q.id,
        number: q.quotationNumber,
        customerName: customerName,
        date: q.issueDate,
        total: q.totalMinor,
        symbol: q.currencySymbol,
        status: DocumentStatus.fromString(q.status),
        kind: _DocKind.quotation,
      );

  factory _DocItem.receipt(Receipt r, {String? customerName}) => _DocItem(
        id: r.id,
        number: r.receiptNumber,
        customerName: customerName,
        date: r.receiptDate,
        total: r.amountMinor,
        symbol: 'Rs.',
        status: DocumentStatus.paid,
        kind: _DocKind.receipt,
      );
}