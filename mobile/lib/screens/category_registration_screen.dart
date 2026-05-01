import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../widgets/app_drawer.dart';

class CategoryRegistrationScreen extends StatefulWidget {
  const CategoryRegistrationScreen({
    super.key,
    required this.apiClient,
    required this.onLogout,
    this.categoryToEdit,
  });

  final ApiClient apiClient;
  final VoidCallback onLogout;
  final Map<String, dynamic>? categoryToEdit;

  @override
  State<CategoryRegistrationScreen> createState() => _CategoryRegistrationScreenState();
}

class _CategoryRegistrationScreenState extends State<CategoryRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  bool _isDefault = false;
  bool _isActive = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.categoryToEdit != null) {
      _nameController.text = widget.categoryToEdit!['name']?.toString() ?? '';
      _descriptionController.text = widget.categoryToEdit!['description']?.toString() ?? '';
      _isDefault = widget.categoryToEdit!['is_default'] == true;
      _isActive = widget.categoryToEdit!['is_active'] ?? true;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _saving = true);
    try {
      if (widget.categoryToEdit != null) {
        await widget.apiClient.updateCategory(
          id: widget.categoryToEdit!['id'] as int,
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim(),
          isDefault: _isDefault,
          isActive: _isActive,
        );
      } else {
        await widget.apiClient.createCategory(
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim(),
          isDefault: _isDefault,
          isActive: _isActive,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('CATEGORIA ${widget.categoryToEdit != null ? 'ATUALIZADA' : 'CADASTRADA'} COM SUCESSO'),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('FALHA AO SALVAR CATEGORIA: $error'.toUpperCase()),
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
          (widget.categoryToEdit != null ? 'Editar Categoria' : 'Cadastro de Categorias').toUpperCase(),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text(
              'INFORMAÇÕES DA CATEGORIA',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'NOME DA CATEGORIA *',
                labelStyle: TextStyle(fontSize: 12, letterSpacing: 1.1),
              ),
              validator: (value) => value == null || value.isEmpty ? 'CAMPO OBRIGATÓRIO' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descriptionController,
              minLines: 3,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'DESCRIÇÃO',
                labelStyle: TextStyle(fontSize: 12, letterSpacing: 1.1),
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: pcdfGold,
              value: _isActive,
              title: const Text(
                'CATEGORIA ATIVA',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87),
              ),
              subtitle: const Text('CATEGORIAS INATIVAS NÃO APARECEM NO REGISTRO DE APREENSÕES', style: TextStyle(fontSize: 10)),
              onChanged: (value) => setState(() => _isActive = value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: pcdfGold,
              value: _isDefault,
              title: const Text(
                'CATEGORIA PADRÃO',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87),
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
                ),
                child: _saving
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(widget.categoryToEdit != null ? 'ATUALIZAR CATEGORIA' : 'CADASTRAR CATEGORIA', style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
