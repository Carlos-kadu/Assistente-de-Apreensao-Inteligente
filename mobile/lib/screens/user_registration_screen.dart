import 'package:flutter/material.dart';

import '../services/api_client.dart';

class UserRegistrationScreen extends StatefulWidget {
  const UserRegistrationScreen({
    super.key,
    required this.apiClient,
    required this.onLogout,
    this.userToEdit,
  });

  final ApiClient apiClient;
  final VoidCallback onLogout;
  final Map<String, dynamic>? userToEdit;

  @override
  State<UserRegistrationScreen> createState() => _UserRegistrationScreenState();
}

class _UserRegistrationScreenState extends State<UserRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _usernameController;
  late final TextEditingController _firstNameController;
  late final TextEditingController _lastNameController;
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;
  String _selectedRole = 'agente';
  bool _isAdmin = false;
  bool _saving = false;

  bool get _isEditing => widget.userToEdit != null;

  @override
  void initState() {
    super.initState();
    final user = widget.userToEdit;
    _usernameController = TextEditingController(text: user?['username']?.toString());
    _firstNameController = TextEditingController(text: user?['first_name']?.toString());
    _lastNameController = TextEditingController(text: user?['last_name']?.toString());
    _emailController = TextEditingController(text: user?['email']?.toString());
    _passwordController = TextEditingController();
    _selectedRole = user?['role']?.toString() ?? 'agente';
    _isAdmin = user?['is_admin'] as bool? ?? false;
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _saving = true);
    try {
      if (_isEditing) {
        await widget.apiClient.updateUser(
          id: widget.userToEdit!['id'] as int,
          username: _usernameController.text.trim(),
          firstName: _firstNameController.text.trim(),
          lastName: _lastNameController.text.trim(),
          email: _emailController.text.trim(),
          role: _selectedRole,
          isAdmin: _isAdmin,
          password: _passwordController.text.isNotEmpty ? _passwordController.text : null,
        );
      } else {
        await widget.apiClient.createUser(
          username: _usernameController.text.trim(),
          firstName: _firstNameController.text.trim(),
          lastName: _lastNameController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
          role: _selectedRole,
          isAdmin: _isAdmin,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_isEditing ? 'Usuário atualizado com sucesso.' : 'Usuário cadastrado com sucesso.')),
      );

      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Falha ao salvar usuário: $error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Editar usuário' : 'Cadastro de usuário')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _usernameController,
              decoration: const InputDecoration(labelText: 'Username *'),
              validator: (value) => value == null || value.isEmpty ? 'Campo obrigatório' : null,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _firstNameController,
              decoration: const InputDecoration(labelText: 'Nome'),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _lastNameController,
              decoration: const InputDecoration(labelText: 'Sobrenome'),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _emailController,
              decoration: const InputDecoration(labelText: 'E-mail'),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _passwordController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: _isEditing ? 'Senha (deixe em branco para não alterar)' : 'Senha *',
              ),
              validator: (value) {
                if (!_isEditing && (value == null || value.length < 6)) {
                  return 'Mínimo 6 caracteres';
                }
                if (_isEditing && value != null && value.isNotEmpty && value.length < 6) {
                  return 'Mínimo 6 caracteres';
                }
                return null;
              },
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _selectedRole,
              decoration: const InputDecoration(labelText: 'Função *'),
              items: const [
                DropdownMenuItem(value: 'agente', child: Text('Agente')),
                DropdownMenuItem(value: 'delegado', child: Text('Delegado')),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => _selectedRole = value);
                }
              },
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              title: const Text('Privilégios de administrador'),
              subtitle: const Text('Permite gerenciar outros usuários e configurações'),
              value: _isAdmin,
              onChanged: (value) {
                setState(() => _isAdmin = value);
              },
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Icon(_isEditing ? Icons.save : Icons.person_add),
              label: Text(_isEditing ? 'Salvar alterações' : 'Cadastrar usuário'),
            ),
          ],
        ),
      ),
    );
  }
}
