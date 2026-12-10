import 'package:glorious_tcc/core/enums/transaction_type.dart';
import 'package:glorious_tcc/features/categories/entities/category.dart';
import 'package:glorious_tcc/features/categories/services/category_service.dart';
import 'package:glorious_tcc/features/financial/controllers/financial_controller.dart';
import 'package:glorious_tcc/features/financial/entities/financial_transaction.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:glorious_tcc/core/errors/error_message.dart';

class FinancialFormPage extends StatefulWidget {
  final FinancialTransaction? transaction;

  const FinancialFormPage({
    super.key,
    this.transaction,
  });

  @override
  State<FinancialFormPage> createState() => _FinancialFormPageState();
}

class _FinancialFormPageState extends State<FinancialFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final _amountController = TextEditingController();

  late final CategoryService _categoryService;

  TransactionType _type = TransactionType.expense;
  DateTime _date = DateTime.now();

  List<Category> _categories = [];
  String? _selectedCategoryUuid;

  bool _isLoadingCategories = false;
  bool _isSaving = false;

  bool get _isEditing => widget.transaction != null;

  @override
  void initState() {
    super.initState();

    final transaction = widget.transaction;

    if (transaction != null) {
      _descriptionController.text = transaction.description ?? '';
      _amountController.text = _formatAmount(transaction.amount);
      _type = transaction.type;
      _date = transaction.date.toLocal();
      _selectedCategoryUuid = transaction.categoryUuid;
    }

    _categoryService = context.read<CategoryService>();

    _loadCategories();
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  String _formatAmount(int amount) {
    final reais = amount ~/ 100;
    final cents = (amount % 100).toString().padLeft(2, '0');

    return '$reais,$cents';
  }

  int? _parseAmount(String value) {
    final normalized = value.trim();

    if (normalized.isEmpty) return null;

    final parts = normalized.contains(',')
        ? normalized.replaceAll('.', '').split(',')
        : normalized.split('.');

    if (parts.length > 2) return null;

    final reais = int.tryParse(parts[0]);
    if (reais == null) return null;

    final decimalPart = parts.length == 2 ? parts[1] : '';

    if (decimalPart.length > 2) return null;

    final cents = int.tryParse(decimalPart.padRight(2, '0'));

    if (cents == null) return null;

    return reais * 100 + cents;
  }

  Future<void> _loadCategories() async {
    setState(() {
      _isLoadingCategories = true;
      _categories = [];
      _selectedCategoryUuid = null;
    });

    try {
      final categories = await _categoryService.findAll(type: _type);

      if (!mounted) return;

      setState(() {
        _categories = categories;

        final currentUuid = widget.transaction?.categoryUuid;

        if (currentUuid != null &&
            categories.any((category) => category.uuid == currentUuid)) {
          _selectedCategoryUuid = currentUuid;
        }
      });
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(readableError(error))),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoadingCategories = false);
      }
    }
  }

  Future<void> _changeType(TransactionType? type) async {
    if (type == null || type == _type) return;

    setState(() {
      _type = type;
    });

    await _loadCategories();
  }

  Future<void> _selectDate() async {
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (selectedDate == null || !mounted) return;

    setState(() => _date = selectedDate);
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final amount = _parseAmount(_amountController.text);

    if (amount == null || amount <= 0) {
      return;
    }

    setState(() => _isSaving = true);

    try {
      final controller = context.read<FinancialController>();

      final description = _descriptionController.text.trim();

      if (_isEditing) {
        await controller.update(
          uuid: widget.transaction!.uuid,
          description: description,
          amount: amount,
          date: _date,
          type: _type,
          categoryUuid: _selectedCategoryUuid!,
        );
      } else {
        await controller.create(
          description: description,
          amount: amount,
          date: _date,
          type: _type,
          categoryUuid: _selectedCategoryUuid!,
        );
      }

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(readableError(error))),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditing ? 'Editar movimentação' : 'Nova movimentação',
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Tipo de movimentação',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            SegmentedButton<TransactionType>(
              segments: const [
                ButtonSegment(
                  value: TransactionType.income,
                  label: Text('Receita'),
                  icon: Icon(Icons.trending_up),
                ),
                ButtonSegment(
                  value: TransactionType.expense,
                  label: Text('Despesa'),
                  icon: Icon(Icons.trending_down),
                ),
              ],
              selected: {_type},
              onSelectionChanged: _isSaving
                  ? null
                  : (selection) => _changeType(selection.first),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Valor',
                hintText: '0,00',
                prefixText: 'R\$ ',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                final amount = _parseAmount(value ?? '');

                if (amount == null || amount <= 0) {
                  return 'Informe um valor válido maior que zero.';
                }

                return null;
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _selectedCategoryUuid,
              decoration: const InputDecoration(
                labelText: 'Categoria',
                border: OutlineInputBorder(),
              ),
              items: _categories.map((category) {
                return DropdownMenuItem(
                  value: category.uuid,
                  child: Text(category.name),
                );
              }).toList(),
              onChanged: _isSaving || _isLoadingCategories
                  ? null
                  : (value) {
                      setState(() => _selectedCategoryUuid = value);
                    },
              validator: (value) {
                if (value == null) {
                  return 'Selecione uma categoria.';
                }

                return null;
              },
            ),
            if (_isLoadingCategories)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(),
              ),
            if (!_isLoadingCategories && _categories.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Nenhuma categoria disponível para este tipo.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: 'Descrição (opcional)',
                hintText: 'Ex.: Compra de materiais',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.sentences,
              maxLines: 2,
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _isSaving ? null : _selectDate,
              icon: const Icon(Icons.calendar_today),
              label: Text('Data: ${_formatDate(_date)}'),
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _isSaving || _isLoadingCategories ? null : _save,
              child: _isSaving
                  ? const CircularProgressIndicator()
                  : Text(
                      _isEditing
                          ? 'Salvar alterações'
                          : 'Cadastrar movimentação',
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
