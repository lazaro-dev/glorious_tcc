import 'package:glorious_tcc/core/enums/transaction_type.dart';
import 'package:glorious_tcc/features/categories/controllers/category_controller.dart';
import 'package:glorious_tcc/features/categories/entities/category.dart';
import 'package:glorious_tcc/features/categories/pages/category_form_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:glorious_tcc/core/errors/error_message.dart';

class CategoryPage extends StatelessWidget {
  const CategoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => CategoryController(
        service: context.read(),
      )..loadCategories(),
      child: const CategoryPageContent(),
    );
  }
}

class CategoryPageContent extends StatelessWidget {
  const CategoryPageContent({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<CategoryController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Categorias'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 8,
              children: [
                _buildFilter(
                  context,
                  'Todas',
                  null,
                  controller.selectedType,
                ),
                _buildFilter(
                  context,
                  'Receitas',
                  TransactionType.income,
                  controller.selectedType,
                ),
                _buildFilter(
                  context,
                  'Despesas',
                  TransactionType.expense,
                  controller.selectedType,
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
        onPressed: () => _openCategoryForm(context),
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildFilter(
    BuildContext context,
    String label,
    TransactionType? type,
    TransactionType? selectedType,
  ) {
    return ChoiceChip(
      label: Text(label),
      selected: selectedType == type,
      onSelected: (_) {
        context.read<CategoryController>().filterByType(type);
      },
    );
  }

  Widget _buildContent(
    BuildContext context,
    CategoryController controller,
  ) {
    if (controller.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (controller.errorMessage != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(controller.errorMessage!),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: controller.loadCategories,
              child: const Text('Tentar novamente'),
            ),
          ],
        ),
      );
    }

    if (controller.categories.isEmpty) {
      return const Center(
        child: Text('Nenhuma categoria cadastrada.'),
      );
    }

    return RefreshIndicator(
      onRefresh: controller.loadCategories,
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 80),
        itemCount: controller.categories.length,
        itemBuilder: (context, index) {
          final category = controller.categories[index];

          return _buildCategoryItem(context, category);
        },
      ),
    );
  }

  Widget _buildCategoryItem(
    BuildContext context,
    Category category,
  ) {
    final isIncome = category.type == TransactionType.income;

    return ListTile(
      leading: CircleAvatar(
        child: Icon(
          isIncome ? Icons.trending_up : Icons.trending_down,
        ),
      ),
      title: Text(category.name),
      subtitle: Text(
        isIncome ? 'Receita' : 'Despesa',
      ),
      trailing: PopupMenuButton<String>(
        onSelected: (value) {
          if (value == 'edit') {
            _openCategoryForm(context, category: category);
          } else if (value == 'delete') {
            _confirmDelete(context, category);
          }
        },
        itemBuilder: (context) => const [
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
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    Category category,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir categoria'),
        content: Text(
          'Deseja realmente excluir "${category.name}"?',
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
      await context.read<CategoryController>().delete(category.uuid);
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(readableError(error))),
      );
    }
  }

  Future<void> _openCategoryForm(
    BuildContext context, {
    Category? category,
  }) async {
    final controller = context.read<CategoryController>();

    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: controller,
          child: CategoryFormPage(category: category),
        ),
      ),
    );

    if (result == true && context.mounted) {
      await controller.loadCategories();
    }
  }
}
