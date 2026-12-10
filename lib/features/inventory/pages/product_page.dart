import 'package:glorious_tcc/core/navigation/main_navigation_controller.dart';
import 'package:glorious_tcc/features/inventory/controllers/product_controller.dart';
import 'package:glorious_tcc/features/inventory/entities/product.dart';
import 'package:glorious_tcc/features/inventory/pages/product_form_page.dart';
import 'package:glorious_tcc/features/inventory/services/product_service.dart';
import 'stock_movement_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:glorious_tcc/core/errors/error_message.dart';

class ProductPage extends StatelessWidget {
  const ProductPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ProductController(
        service: context.read<ProductService>(),
      )..loadProducts(),
      child: const ProductPageContent(),
    );
  }
}

class ProductPageContent extends StatefulWidget {
  const ProductPageContent({super.key});

  @override
  State<ProductPageContent> createState() => _ProductPageContentState();
}

class _ProductPageContentState extends State<ProductPageContent> {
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

    if (_previousIndex != 2 && currentIndex == 2) {
      context.read<ProductController>().loadProducts();
    }

    _previousIndex = currentIndex;
  }

  @override
  void dispose() {
    _navigationController?.removeListener(_onNavigationChanged);
    super.dispose();
  }

  Future<void> _confirmDelete(
    BuildContext context,
    Product product,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Excluir produto'),
          content: Text(
            'Deseja realmente excluir "${product.name}"?',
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

    if (confirmed != true || !context.mounted) return;

    try {
      await context.read<ProductController>().delete(product.uuid);

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Produto excluído com sucesso.'),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(readableError(error))),
      );
    }
  }

  Future<void> _openProductForm(
    BuildContext context, {
    Product? product,
  }) async {
    final controller = context.read<ProductController>();

    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: controller,
          child: ProductFormPage(product: product),
        ),
      ),
    );

    if (result == true && context.mounted) {
      await controller.loadProducts();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ProductController>();

    return Scaffold(
      body: _buildContent(context, controller),
      floatingActionButton: FloatingActionButton(
        heroTag: null,
        onPressed: () => _openProductForm(context),
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    ProductController controller,
  ) {
    if (controller.isLoading && controller.products.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (controller.errorMessage != null && controller.products.isEmpty) {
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
                onPressed: controller.loadProducts,
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
      );
    }

    if (controller.products.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.inventory_2_outlined,
                size: 64,
              ),
              SizedBox(height: 16),
              Text(
                'Nenhum produto cadastrado.',
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 8),
              Text(
                'Toque no botão + para cadastrar seu primeiro produto.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: controller.loadProducts,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: controller.products.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final product = controller.products[index];

          return _ProductTile(
            product: product,
            onEdit: () => _openProductForm(
              context,
              product: product,
            ),
            onDelete: () => _confirmDelete(
              context,
              product,
            ),
          );
        },
      ),
    );
  }
}

class _ProductTile extends StatelessWidget {
  final Product product;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ProductTile({
    required this.product,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        vertical: 4,
        horizontal: 8,
      ),
      leading: const CircleAvatar(
        child: Icon(Icons.inventory_2_outlined),
      ),
      title: Text(product.name),
      subtitle: Text(
        product.description?.isNotEmpty == true
            ? '${product.description}\nUnidade: ${product.unit}'
            : 'Unidade: ${product.unit}',
      ),
      isThreeLine: product.description?.isNotEmpty == true,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => StockMovementPage(product: product),
          ),
        );
      },
      trailing: PopupMenuButton<String>(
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
    );
  }
}
