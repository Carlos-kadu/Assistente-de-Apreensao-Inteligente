import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../widgets/app_drawer.dart';

class ChecklistRegistrationScreen extends StatefulWidget {
  const ChecklistRegistrationScreen({
    super.key,
    required this.apiClient,
    required this.onLogout,
    this.checklistToEdit,
  });

  final ApiClient apiClient;
  final VoidCallback onLogout;
  final Map<String, dynamic>? checklistToEdit;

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
    if (widget.checklistToEdit != null) {
      _nameController.text = widget.checklistToEdit!['name']?.toString() ?? '';
      _descriptionController.text = widget.checklistToEdit!['description']?.toString() ?? '';
      _isDefault = widget.checklistToEdit!['is_default'] == true;
      _selectedCategory = widget.checklistToEdit!['category_id'] as int?;

      final items = widget.checklistToEdit!['items'] as List?;
      if (items != null) {
        _itemsController.text = items.map((e) => e['name'] ?? '').join('\n');
      }
    }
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
        SnackBar(
          content: Text('FALHA AO CARREGAR CATEGORIAS: $error'.toUpperCase()),
        ),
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
        const SnackBar(
          content: Text('INFORME AO MENOS UM ITEM DE CHECKLIST'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      if (widget.checklistToEdit != null) {
        await widget.apiClient.updateChecklist(
          id: widget.checklistToEdit!['id'] as int,
          categoryId: _selectedCategory,
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim(),
          checklistItems: checklistItems,
          isDefault: _isDefault,
        );
      } else {
        await widget.apiClient.createChecklist(
          categoryId: _selectedCategory,
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim(),
          checklistItems: checklistItems,
          isDefault: _isDefault,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('CHECKLIST ${widget.checklistToEdit != null ? 'ATUALIZADO' : 'CADASTRADO'} COM SUCESSO'),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('FALHA AO CADASTRAR CHECKLIST: $error'.toUpperCase()),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);
    const bgGrey = Color(0xFFF5F5F7);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          (widget.checklistToEdit != null ? 'Editar Checklist' : 'Cadastro de Checklists').toUpperCase(),
        ),
      ),
      body: _loadingCategories
          ? const Center(child: CircularProgressIndicator(color: pcdfGold))
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const Text(
                    'INFORMAÇÕES DO CHECKLIST',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int?>(
                    value: _selectedCategory,
                    style: const TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.bold),
                    decoration: const InputDecoration(
                      labelText: 'CATEGORIA (OPCIONAL)',
                      labelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.1),
                      filled: false,
                      floatingLabelBehavior: FloatingLabelBehavior.always,
                      floatingLabelStyle: TextStyle(color: pcdfGold),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('SEM CATEGORIA', style: TextStyle(fontSize: 11)),
                      ),
                      ..._categories.map(
                        (category) => DropdownMenuItem<int?>(
                          value: category['id'] as int,
                          child: Text((category['name']?.toString() ?? 'CATEGORIA').toUpperCase(), style: const TextStyle(fontSize: 11)),
                        ),
                      ),
                    ],
                    onChanged: (value) => setState(() => _selectedCategory = value),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _nameController,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    decoration: const InputDecoration(
                      labelText: 'NOME DO CHECKLIST *',
                      labelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.1),
                      filled: false,
                      floatingLabelBehavior: FloatingLabelBehavior.always,
                      floatingLabelStyle: TextStyle(color: pcdfGold),
                    ),
                    validator: (value) => value == null || value.isEmpty ? 'CAMPO OBRIGATÓRIO' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _descriptionController,
                    minLines: 2,
                    maxLines: 4,
                    style: const TextStyle(fontSize: 13),
                    decoration: const InputDecoration(
                      labelText: 'DESCRIÇÃO',
                      labelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.1),
                      filled: false,
                      floatingLabelBehavior: FloatingLabelBehavior.always,
                      floatingLabelStyle: TextStyle(color: pcdfGold),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _itemsController,
                    minLines: 5,
                    maxLines: 10,
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      labelText: 'ITENS DO CHECKLIST (UM POR LINHA) *',
                      labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.1),
                      filled: false,
                      floatingLabelBehavior: FloatingLabelBehavior.always,
                      floatingLabelStyle: const TextStyle(color: pcdfGold),
                      hintText: 'EX: VERIFICAR NÚMERO DE SÉRIE\nFOTOGRAFAR DANOS VISÍVEIS',
                      hintStyle: TextStyle(color: Colors.grey.withOpacity(0.5), fontWeight: FontWeight.normal, fontSize: 11),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeColor: pcdfGold,
                    value: _isDefault,
                    title: const Text(
                      'CHECKLIST PADRÃO',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black87, letterSpacing: 1.1),
                    ),
                    onChanged: (value) => setState(() => _isDefault = value),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _saving ? null : _save,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: pcdfGold,
                        foregroundColor: Colors.white,
                        elevation: 0,
                      ),
                      child: _saving
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(widget.checklistToEdit != null ? 'ATUALIZAR CHECKLIST' : 'CADASTRAR CHECKLIST', style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1)),
                    ),
                  ),
                ],
              ),
            ),
          );
  }
}
