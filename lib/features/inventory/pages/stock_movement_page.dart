import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:glorious_tcc/core/enums/stock_movement_type.dart';
import 'package:glorious_tcc/core/enums/sync_status.dart';
import 'package:glorious_tcc/features/inventory/controllers/stock_movement_controller.dart';
import 'package:glorious_tcc/features/inventory/entities/product.dart';
import 'package:glorious_tcc/features/inventory/entities/stock_movement.dart';
import 'package:glorious_tcc/features/inventory/services/stock_movement_service.dart';
import 'stock_movement_form_page.dart';
import 'package:glorious_tcc/core/errors/error_message.dart';

class StockMovementPage extends StatelessWidget {
  final Product product;

  const StockMovementPage({
    super.key,
    required this.product,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => StockMovementController(
        service: context.read<StockMovementService>(),
      )..loadMovements(productUuid: product.uuid),
      child: _StockMovementPageContent(product: product),
    );
  }
}

class _StockMovementPageContent extends StatefulWidget {
  final Product product;

  const _StockMovementPageContent({
    required this.product,
  });

  @override
  State<_StockMovementPageContent> createState() =>
      _StockMovementPageContentState();
}

class _StockMovementPageContentState extends State<_StockMovementPageContent> {
  late Future<double> _balanceFuture;

  @override
  void initState() {
    super.initState();

    _balanceFuture = context
        .read<StockMovementController>()
        .calculateBalance(widget.product.uuid);
  }

  String _formatDate(DateTime date) {
    final localDate = date.toLocal();

    final day = localDate.day.toString().padLeft(2, '0');
    final month = localDate.month.toString().padLeft(2, '0');
    final year = localDate.year;

    return '$day/$month/$year';
  }

  String _formatQuantity(double quantity) {
    return quantity.toStringAsFixed(
      quantity == quantity.truncateToDouble() ? 0 : 2,
    );
  }

  Future<void> _refreshData() async {
    final controller = context.read<StockMovementController>();

    await controller.loadMovements(
      productUuid: widget.product.uuid,
    );

    if (!mounted) return;

    setState(() {
      _balanceFuture = controller.calculateBalance(
        widget.product.uuid,
      );
    });
  }

  Future<void> _openMovementForm({
    StockMovement? movement,
  }) async {
    final controller = context.read<StockMovementController>();

    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: controller,
          child: StockMovementFormPage(
            product: widget.product,
            movement: movement,
          ),
        ),
      ),
    );

    if (!mounted) return;

    await _refreshData();
  }

  Future<void> _confirmDelete(StockMovement movement) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Excluir movimentação'),
          content: const Text(
            'Deseja realmente excluir esta movimentação? Como ela ainda '
            'não foi aceita pelo servidor, será removida deste dispositivo.',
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
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      await context.read<StockMovementController>().delete(
            movement.uuid,
          );

      if (!mounted) return;

      await _refreshData();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Movimentação excluída com sucesso.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(readableError(error))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<StockMovementController>();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.product.name),
      ),
      body: Column(
        children: [
          _buildBalanceCard(),
          const Divider(height: 1),
          Expanded(
            child: _buildMovementList(controller),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => _openMovementForm(),
        icon: const Icon(Icons.add),
        label: const Text('Movimentar'),
      ),
    );
  }

  Widget _buildBalanceCard() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Saldo atual'),
                const SizedBox(height: 8),
                FutureBuilder<double>(
                  future: _balanceFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const CircularProgressIndicator();
                    }

                    if (snapshot.hasError) {
                      return const Text(
                        'Não foi possível carregar o saldo.',
                      );
                    }

                    return Text(
                      '${_formatQuantity(snapshot.data ?? 0)} ${widget.product.unit}',
                      style: Theme.of(context).textTheme.headlineMedium,
                    );
                  },
                ),
                if (widget.product.description != null) ...[
                  const SizedBox(height: 8),
                  Text(widget.product.description!),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMovementList(
    StockMovementController controller,
  ) {
    if (controller.isLoading && controller.movements.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (controller.errorMessage != null && controller.movements.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                controller.errorMessage!,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => controller.loadMovements(
                  productUuid: widget.product.uuid,
                ),
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
      );
    }

    if (controller.movements.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.swap_vert,
                size: 56,
              ),
              SizedBox(height: 16),
              Text('Nenhuma movimentação registrada.'),
              SizedBox(height: 8),
              Text(
                'As entradas e saídas deste produto aparecerão aqui.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refreshData,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: controller.movements.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final movement = controller.movements[index];

          return _MovementTile(
            movement: movement,
            unit: widget.product.unit,
            formatDate: _formatDate,
            formatQuantity: _formatQuantity,
            onEdit: () => _openMovementForm(
              movement: movement,
            ),
            onDelete: () => _confirmDelete(movement),
          );
        },
      ),
    );
  }
}

class _MovementTile extends StatelessWidget {
  final StockMovement movement;
  final String unit;
  final String Function(DateTime) formatDate;
  final String Function(double) formatQuantity;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _MovementTile({
    required this.movement,
    required this.unit,
    required this.formatDate,
    required this.formatQuantity,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isEntry = movement.type == StockMovementType.entry;
    final isRejected = movement.syncStatus == SyncStatus.rejected;
    final isPending = movement.syncStatus == SyncStatus.pending;
    final isSynced = movement.syncStatus == SyncStatus.synced;

    return ListTile(
      leading: CircleAvatar(
        child: Icon(
          isEntry ? Icons.arrow_downward : Icons.arrow_upward,
        ),
      ),
      title: Text(
        isEntry ? 'Entrada' : 'Saída',
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (movement.description?.isNotEmpty == true)
            Text(movement.description!),
          Text(formatDate(movement.date)),
          if (isRejected) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(
                  Icons.error_outline,
                  color: Colors.red,
                  size: 16,
                ),
                const SizedBox(width: 4),
                const Expanded(
                  child: Text(
                    'Não sincronizada',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            if (movement.syncMessage?.isNotEmpty == true)
              Text(
                movement.syncMessage!,
                style: const TextStyle(
                  color: Colors.red,
                ),
              ),
          ] else if (isPending) ...[
            const SizedBox(height: 4),
            const Row(
              children: [
                Icon(
                  Icons.cloud_upload_outlined,
                  size: 16,
                ),
                SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Aguardando sincronização',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      isThreeLine: isRejected || isPending,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              '${isEntry ? '+' : '-'}${formatQuantity(movement.quantity)} $unit',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: isEntry ? Colors.green : Colors.red,
              ),
            ),
          ),
          // Movimentações aceitas pelo servidor são imutáveis: em vez das
          // opções de edição, o cadeado explica como corrigir o saldo.
          if (isSynced)
            IconButton(
              icon: const Icon(Icons.lock_outline),
              tooltip: 'Movimentação sincronizada',
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Movimentações já sincronizadas não podem ser alteradas '
                      'nem excluídas. Para corrigir o saldo, registre uma '
                      'movimentação de ajuste.',
                    ),
                  ),
                );
              },
            )
          else
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'edit') {
                  onEdit();
                } else if (value == 'delete') {
                  onDelete();
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'edit',
                  child: Row(
                    children: [
                      Icon(Icons.edit_outlined),
                      SizedBox(width: 8),
                      Text('Editar'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline),
                      SizedBox(width: 8),
                      Text('Excluir'),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
