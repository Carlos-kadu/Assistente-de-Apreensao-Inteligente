import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../widgets/app_drawer.dart';

class ChecklistRegistrationScreen extends StatefulWidget {
  const ChecklistRegistrationScreen({
    super.key,
    required this.apiClient,
    required this.onLogout,
  });

  final ApiClient apiClient;
  final VoidCallback onLogout;

  @override
  State<ChecklistRegistrationScreen> createState() => _ChecklistRegistrationScreenState();
}

class _ChecklistRegistrationScreenState extends State<ChecklistRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _itemsController = TextEditingController();

  bool _loadingCategories = true;
  bool _saving = false;
  List<Map<String, dynamic>> _categories = [];
  int? _selectedCategory;
  bool _isDefault = false;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _itemsController.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    setState(() => _loadingCategories = true);
    try {
      final categories = await widget.apiClient.listCategories();
      if (!mounted) return;
      setState(() => _categories = categories);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Falha ao carregar categorias: $error')),
      );
    } finally {
      if (mounted) setState(() => _loadingCategories = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final checklistItems = _itemsController.text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    if (checklistItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe ao menos um item de checklist.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await widget.apiClient.createChecklist(
        categoryId: _selectedCategory,
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        checklistItems: checklistItems,
        isDefault: _isDefault,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Checklist cadastrado com sucesso.')),
      );
      _formKey.currentState!.reset();
      _nameController.clear();
      _descriptionController.clear();
      _itemsController.clear();
      setState(() {
        _selectedCategory = null;
        _isDefault = false;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Falha ao cadastrar checklist: $error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cadastro de Checklists')),
      body: _loadingCategories
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  DropdownButtonFormField<int?>(
                    value: _selectedCategory,
                    decoration: const InputDecoration(labelText: 'Categoria (opcional)'),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Sem categoria'),
                      ),
                      ..._categories.map(
                        (category) => DropdownMenuItem<int?>(
                          value: category['id'] as int,
                          child: Text(category['name']?.toString() ?? 'Categoria'),
                        ),
                      ),
                    ],
                    onChanged: (value) => setState(() => _selectedCategory = value),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(labelText: 'Nome do checklist *'),
                    validator: (value) => value == null || value.isEmpty ? 'Campo obrigatorio' : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _descriptionController,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'Descricao'),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _itemsController,
                    minLines: 4,
                    maxLines: 8,
                    decoration: const InputDecoration(
                      labelText: 'Itens do checklist (um por linha) *',
                    ),
                  ),
                  SwitchListTile(
                    value: _isDefault,
                    title: const Text('Checklist padrao'),
                    onChanged: (value) => setState(() => _isDefault = value),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Cadastrar checklist'),
                  ),
                ],
              ),
            ),
    );
  }
}
