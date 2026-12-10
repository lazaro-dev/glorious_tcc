import 'package:glorious_tcc/core/enums/transaction_type.dart';
import 'package:glorious_tcc/core/navigation/main_navigation_controller.dart';
import 'package:glorious_tcc/features/categories/pages/category_page.dart';
import 'package:glorious_tcc/features/financial/controllers/financial_controller.dart';
import 'package:glorious_tcc/features/financial/entities/financial_transaction.dart';
import 'package:glorious_tcc/features/financial/services/financial_transaction_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'financial_form_page.dart';
import 'package:glorious_tcc/core/errors/error_message.dart';

class FinancialPage extends StatelessWidget {
  const FinancialPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => FinancialController(
        service: context.read<FinancialTransactionService>(),
      )..loadTransactions(),
      child: const FinancialPageContent(),
    );
  }
}

class FinancialPageContent extends StatefulWidget {
  const FinancialPageContent({super.key});

  @override
  State<FinancialPageContent> createState() => _FinancialPageContentState();
}

class _FinancialPageContentState extends State<FinancialPageContent> {
  MainNavigationController? _navigationController;
  int? _previousIndex;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final navigationController = context.read<MainNavigationController>();

    if (_navigationController != navigationController) {
      _navigationController?.removeListener(_onNavigationChanged);

      _navigationController = navigationController;
      _previousIndex = navigationController.selectedIndex;

      navigationController.addListener(_onNavigationChanged);
    }
  }

  void _onNavigationChanged() {
    final currentIndex = _navigationController!.selectedIndex;

    if (_previousIndex != 1 && currentIndex == 1) {
      context.read<FinancialController>().loadTransactions();
    }

    _previousIndex = currentIndex;
  }

  @override
  void dispose() {
    _navigationController?.removeListener(_onNavigationChanged);
    super.dispose();
  }

  Future<void> _openCategories(BuildContext context) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const CategoryPage(),
      ),
    );
  }

  Future<void> _openTransactionForm(
    BuildContext context, {
    FinancialTransaction? transaction,
  }) async {
    final controller = context.read<FinancialController>();

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: controller,
          child: FinancialFormPage(transaction: transaction),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    FinancialTransaction transaction,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir movimentação'),
        content: const Text(
          'Deseja realmente excluir esta movimentação?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await context.read<FinancialController>().delete(transaction.uuid);

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Movimentação excluída com sucesso.'),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(readableError(error))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<FinancialController>();

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _openCategories(context),
                  icon: const Icon(Icons.category_outlined),
                  label: const Text('Gerenciar categorias'),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _FilterButton(
                      label: 'Todas',
                      selected: controller.selectedType == null,
                      onPressed: () => controller.filterByType(null),
                    ),
                    const SizedBox(width: 8),
                    _FilterButton(
                      label: 'Receitas',
                      selected:
                          controller.selectedType == TransactionType.income,
                      onPressed: () => controller.filterByType(
                        TransactionType.income,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _FilterButton(
                      label: 'Despesas',
                      selected:
                          controller.selectedType == TransactionType.expense,
                      onPressed: () => controller.filterByType(
                        TransactionType.expense,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _buildContent(context, controller),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: null,
        onPressed: () => _openTransactionForm(context),
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    FinancialController controller,
  ) {
    if (controller.isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (controller.errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(controller.errorMessage!),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: controller.loadTransactions,
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
      );
    }

    if (controller.transactions.isEmpty) {
      return const Center(
        child: Text('Nenhuma movimentação encontrada.'),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
      itemCount: controller.transactions.length,
      separatorBuilder: (_, __) => const Divider(),
      itemBuilder: (context, index) {
        final transaction = controller.transactions[index];

        return _TransactionTile(
          transaction: transaction,
          onEdit: () => _openTransactionForm(
            context,
            transaction: transaction,
          ),
          onDelete: () => _confirmDelete(context, transaction),
        );
      },
    );
  }
}

class _TransactionTile extends StatelessWidget {
  final FinancialTransaction transaction;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _TransactionTile({
    required this.transaction,
    required this.onEdit,
    required this.onDelete,
  });

  String _formatAmount(int amount) {
    final value = (amount / 100).toStringAsFixed(2);
    return 'R\$ ${value.replaceAll('.', ',')}';
  }

  String _formatDate(DateTime date) {
    final localDate = date.toLocal();

    return '${localDate.day.toString().padLeft(2, '0')}/'
        '${localDate.month.toString().padLeft(2, '0')}/'
        '${localDate.year}';
  }

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.type == TransactionType.income;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        child: Icon(
          isIncome ? Icons.arrow_downward : Icons.arrow_upward,
        ),
      ),
      title: Text(
        transaction.description?.isNotEmpty == true
            ? transaction.description!
            : (isIncome ? 'Receita' : 'Despesa'),
      ),
      subtitle: Text(_formatDate(transaction.date)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _formatAmount(transaction.amount),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: isIncome ? Colors.green : Colors.red,
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'edit') onEdit();
              if (value == 'delete') onDelete();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'edit',
                child: Text('Editar'),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Text('Excluir'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onPressed;

  const _FilterButton({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor:
              selected ? Theme.of(context).colorScheme.primaryContainer : null,
        ),
        child: Text(label),
      ),
    );
  }
}
