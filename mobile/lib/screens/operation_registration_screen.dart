import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/api_client.dart';

class OperationRegistrationScreen extends StatefulWidget {
  const OperationRegistrationScreen({
    super.key,
    required this.apiClient,
    required this.onLogout,
    this.operationToEdit,
  });

  final ApiClient apiClient;
  final VoidCallback onLogout;
  final Map<String, dynamic>? operationToEdit;

  @override
  State<OperationRegistrationScreen> createState() => _OperationRegistrationScreenState();
}

class _OperationRegistrationScreenState extends State<OperationRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _dateFormat = DateFormat('dd/MM/yyyy');

  late final TextEditingController _nameController;
  late final TextEditingController _dateController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _cepController;
  late final TextEditingController _stateController;
  late final TextEditingController _cityController;
  late final TextEditingController _neighborhoodController;
  late final TextEditingController _streetController;
  late final TextEditingController _numberController;
  late final TextEditingController _complementController;
  late final TextEditingController _latitudeController;
  late final TextEditingController _longitudeController;

  bool _saving = false;
  bool get _isEditing => widget.operationToEdit != null;

  @override
  void initState() {
    super.initState();
    final op = widget.operationToEdit;
    _nameController = TextEditingController(text: op?['name']?.toString());

    // Converte data do banco (YYYY-MM-DD) para PT-BR (DD/MM/YYYY)
    String initialDate = '';
    if (op?['date'] != null) {
      try {
        final parsedDate = DateTime.parse(op!['date'].toString());
        initialDate = _dateFormat.format(parsedDate);
      } catch (_) {
        initialDate = op!['date'].toString();
      }
    } else {
      initialDate = _dateFormat.format(DateTime.now());
    }
    _dateController = TextEditingController(text: initialDate);

    _descriptionController = TextEditingController(text: op?['description']?.toString());
    _cepController = TextEditingController(text: op?['cep']?.toString());
    _stateController = TextEditingController(text: op?['state']?.toString());
    _cityController = TextEditingController(text: op?['city']?.toString());
    _neighborhoodController = TextEditingController(text: op?['neighborhood']?.toString());
    _streetController = TextEditingController(text: op?['street']?.toString());
    _numberController = TextEditingController(text: op?['number']?.toString());
    _complementController = TextEditingController(text: op?['complement']?.toString());
    _latitudeController = TextEditingController(text: op?['latitude']?.toString());
    _longitudeController = TextEditingController(text: op?['longitude']?.toString());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dateController.dispose();
    _descriptionController.dispose();
    _cepController.dispose();
    _stateController.dispose();
    _cityController.dispose();
    _neighborhoodController.dispose();
    _streetController.dispose();
    _numberController.dispose();
    _complementController.dispose();
    _latitudeController.dispose();
    _longitudeController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    DateTime initial;
    try {
      initial = _dateFormat.parse(_dateController.text);
    } catch (_) {
      initial = DateTime.now();
    }

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
      locale: const Locale('pt', 'BR'),
    );
    if (picked != null) {
      setState(() {
        _dateController.text = _dateFormat.format(picked);
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      final name = _nameController.text.trim();

      // Converte data PT-BR (DD/MM/YYYY) de volta para ISO (YYYY-MM-DD) para o backend
      String apiDate;
      try {
        final parsed = _dateFormat.parse(_dateController.text);
        apiDate = DateFormat('yyyy-MM-dd').format(parsed);
      } catch (e) {
        throw Exception('Formato de data inválido');
      }

      final description = _descriptionController.text.trim();
      final cep = _cepController.text.trim();
      final state = _stateController.text.trim();
      final city = _cityController.text.trim();
      final neighborhood = _neighborhoodController.text.trim();
      final street = _streetController.text.trim();
      final number = _numberController.text.trim();
      final complement = _complementController.text.trim();
      final lat = double.tryParse(_latitudeController.text.replaceAll(',', '.'));
      final lon = double.tryParse(_longitudeController.text.replaceAll(',', '.'));

      if (_isEditing) {
        await widget.apiClient.updateOperation(
          id: widget.operationToEdit!['id'] as int,
          name: name,
          date: apiDate,
          description: description,
          cep: cep,
          state: state,
          city: city,
          neighborhood: neighborhood,
          street: street,
          number: number,
          complement: complement,
          latitude: lat,
          longitude: lon,
        );
      } else {
        await widget.apiClient.createOperation(
          name: name,
          date: apiDate,
          description: description,
          cep: cep,
          state: state,
          city: city,
          neighborhood: neighborhood,
          street: street,
          number: number,
          complement: complement,
          latitude: lat,
          longitude: lon,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_isEditing ? 'Operação atualizada com sucesso.' : 'Operação cadastrada com sucesso.')),
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Falha ao salvar operação: $error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Editar operação' : 'Nova operação')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Nome da Operação *', hintText: 'Ex: Operação Shark'),
              validator: (value) => value == null || value.isEmpty ? 'Campo obrigatório' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _dateController,
              readOnly: true,
              onTap: _selectDate,
              decoration: const InputDecoration(
                labelText: 'Data *',
                prefixIcon: Icon(Icons.calendar_today_rounded),
                hintText: 'DD/MM/AAAA',
              ),
              validator: (value) => value == null || value.isEmpty ? 'Campo obrigatório' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descriptionController,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Descrição / Objetivo', alignLabelWithHint: true),
            ),
            const SizedBox(height: 24),
            const Text('Localização', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const Divider(),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _cepController,
                    decoration: const InputDecoration(labelText: 'CEP', hintText: '00000-000'),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _stateController,
                    decoration: const InputDecoration(labelText: 'UF', hintText: 'Ex: DF'),
                    maxLength: 2,
                    buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _cityController,
              decoration: const InputDecoration(labelText: 'Cidade'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _neighborhoodController,
              decoration: const InputDecoration(labelText: 'Bairro'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _streetController,
              decoration: const InputDecoration(labelText: 'Logradouro (Rua/Avenida)'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _numberController,
                    decoration: const InputDecoration(labelText: 'Número'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _complementController,
                    decoration: const InputDecoration(labelText: 'Complemento'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _latitudeController,
                    decoration: const InputDecoration(
                      labelText: 'Latitude',
                      hintText: 'Ex: -15.7938',
                      helperText: 'Ex: -15.7938',
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _longitudeController,
                    decoration: const InputDecoration(
                      labelText: 'Longitude',
                      hintText: 'Ex: -47.8827',
                      helperText: 'Ex: -47.8827',
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Icon(_isEditing ? Icons.save_rounded : Icons.check_circle_rounded),
              label: Text(_isEditing ? 'Salvar alterações' : 'Cadastrar operação'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
