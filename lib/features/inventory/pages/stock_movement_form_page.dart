
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:glorious_tcc/core/enums/stock_movement_type.dart';
import 'package:glorious_tcc/features/inventory/controllers/stock_movement_controller.dart';
import 'package:glorious_tcc/features/inventory/entities/product.dart';
import 'package:glorious_tcc/features/inventory/entities/stock_movement.dart';
import 'package:glorious_tcc/core/errors/error_message.dart';

class StockMovementFormPage extends StatefulWidget {
  final Product product;
  final StockMovement? movement;

  const StockMovementFormPage({
    super.key,
    required this.product,
    this.movement,
  });

  @override
  State<StockMovementFormPage> createState() =>
      _StockMovementFormPageState();
}

class _StockMovementFormPageState
    extends State<StockMovementFormPage> {
  final _formKey = GlobalKey<FormState>();

  final _quantityController = TextEditingController();
  final _descriptionController = TextEditingController();

  StockMovementType _type = StockMovementType.entry;
  DateTime _date = DateTime.now();

  bool _isSaving = false;

  bool get _isEditing => widget.movement != null;

  @override
  void initState() {
    super.initState();

    final movement = widget.movement;

    if (movement != null) {
      _type = movement.type;
      _quantityController.text =
          movement.quantity.toString().replaceAll('.', ',');
      _descriptionController.text = movement.description ?? '';
      _date = movement.date.toLocal();
    }
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _descriptionController.dispose();

    super.dispose();
  }

  double? _parseQuantity(String value) {
    final normalized = value.trim().replaceAll(',', '.');

    if (normalized.isEmpty) {
      return null;
    }

    return double.tryParse(normalized);
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
  }

  Future<void> _selectDate() async {
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (selectedDate == null || !mounted) return;

    setState(() {
      _date = DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day,
      );
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final quantity = _parseQuantity(_quantityController.text);

    if (quantity == null || quantity <= 0) return;

    setState(() => _isSaving = true);

    try {
      final controller = context.read<StockMovementController>();

      if (_isEditing) {
        await controller.update(
          uuid: widget.movement!.uuid,
          productUuid: widget.product.uuid,
          type: _type,
          quantity: quantity,
          date: _date,
          description: _descriptionController.text,
        );
      } else {
        await controller.create(
          productUuid: widget.product.uuid,
          type: _type,
          quantity: quantity,
          date: _date,
          description: _descriptionController.text,
        );
      }

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(readableError(error)),
        ),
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
            Text(
              widget.product.name,
              style: Theme.of(context).textTheme.titleLarge,
            ),

            const SizedBox(height: 4),

            Text(
              'Unidade: ${widget.product.unit}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),

            const SizedBox(height: 24),

            const Text('Tipo de movimentação'),

            const SizedBox(height: 8),

            SegmentedButton<StockMovementType>(
              segments: const [
                ButtonSegment(
                  value: StockMovementType.entry,
                  label: Text('Entrada'),
                  icon: Icon(Icons.arrow_downward),
                ),
                ButtonSegment(
                  value: StockMovementType.exit,
                  label: Text('Saída'),
                  icon: Icon(Icons.arrow_upward),
                ),
              ],
              selected: {_type},
              onSelectionChanged: _isSaving
                  ? null
                  : (selection) {
                      setState(() {
                        _type = selection.first;
                      });
                    },
            ),

            const SizedBox(height: 24),

            TextFormField(
              controller: _quantityController,
              enabled: !_isSaving,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Quantidade',
                hintText: 'Ex.: 10,5',
                suffixText: widget.product.unit,
                border: const OutlineInputBorder(),
              ),
              validator: (value) {
                final quantity = _parseQuantity(value ?? '');

                if (quantity == null || quantity <= 0) {
                  return 'Informe uma quantidade válida.';
                }

                if (!quantity.isFinite) {
                  return 'Informe uma quantidade válida.';
                }

                return null;
              },
            ),

            const SizedBox(height: 16),

            TextFormField(
              controller: _descriptionController,
              enabled: !_isSaving,
              textCapitalization: TextCapitalization.sentences,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Descrição',
                hintText: 'Descrição opcional',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),

            const SizedBox(height: 16),

            OutlinedButton.icon(
              onPressed: _isSaving ? null : _selectDate,
              icon: const Icon(Icons.calendar_today),
              label: Text('Data: ${_formatDate(_date)}'),
            ),

            const SizedBox(height: 24),

            ElevatedButton(
              onPressed: _isSaving ? null : _save,
              child: _isSaving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : Text(
                      _isEditing
                          ? 'Salvar alterações'
                          : 'Registrar movimentação',
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
