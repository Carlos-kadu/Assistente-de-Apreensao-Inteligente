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
  late final TextEditingController _registrationController;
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
    _registrationController = TextEditingController(text: user?['registration_number']?.toString());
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
    _registrationController.dispose();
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
          registrationNumber: _registrationController.text.trim(),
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
          registrationNumber: _registrationController.text.trim(),
          isAdmin: _isAdmin,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text((_isEditing ? 'Usuário atualizado com sucesso' : 'Usuário cadastrado com sucesso').toUpperCase()),
        ),
      );

      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('FALHA AO SALVAR USUÁRIO: $error'.toUpperCase()),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          (_isEditing ? 'Editar Usuário' : 'Cadastro de Usuário').toUpperCase(),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            _buildSectionTitle('IDENTIFICAÇÃO'),
            const SizedBox(height: 16),
            TextFormField(
              controller: _usernameController,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              decoration: const InputDecoration(
                labelText: 'USERNAME',
                labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
              ),
              validator: (value) => value == null || value.isEmpty ? 'CAMPO OBRIGATÓRIO' : null,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _firstNameController,
                    style: const TextStyle(fontSize: 14),
                    decoration: const InputDecoration(
                      labelText: 'NOME',
                      labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _lastNameController,
                    style: const TextStyle(fontSize: 14),
                    decoration: const InputDecoration(
                      labelText: 'SOBRENOME',
                      labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _emailController,
              style: const TextStyle(fontSize: 14),
              decoration: const InputDecoration(
                labelText: 'E-MAIL',
                labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
              ),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _registrationController,
              style: const TextStyle(fontSize: 14),
              decoration: const InputDecoration(
                labelText: 'MATRÍCULA',
                labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
              ),
            ),
            const SizedBox(height: 32),
            _buildSectionTitle('ACESSO E FUNÇÃO'),
            const SizedBox(height: 16),
            TextFormField(
              controller: _passwordController,
              obscureText: true,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                labelText: (_isEditing ? 'SENHA (DEIXE EM BRANCO PARA MANTER)' : 'SENHA').toUpperCase(),
                labelStyle: const TextStyle(fontSize: 11, letterSpacing: 1.1),
              ),
              validator: (value) {
                if (!_isEditing && (value == null || value.length < 6)) {
                  return 'MÍNIMO 6 CARACTERES';
                }
                if (_isEditing && value != null && value.isNotEmpty && value.length < 6) {
                  return 'MÍNIMO 6 CARACTERES';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _selectedRole,
              style: const TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.bold),
              decoration: const InputDecoration(
                labelText: 'FUNÇÃO',
                labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
              ),
              items: const [
                DropdownMenuItem(value: 'agente', child: Text('AGENTE', style: TextStyle(fontSize: 11))),
                DropdownMenuItem(value: 'delegado', child: Text('DELEGADO', style: TextStyle(fontSize: 11))),
                DropdownMenuItem(value: 'escrivao', child: Text('ESCRIVÃO', style: TextStyle(fontSize: 11))),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => _selectedRole = value);
                }
              },
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              title: Text('PRIVILÉGIOS DE ADMINISTRADOR'.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1.1)),
              subtitle: Text('PERMITE GERENCIAR OUTROS USUÁRIOS E CONFIGURAÇÕES'.toUpperCase(), style: const TextStyle(fontSize: 10, letterSpacing: 1.0)),
              value: _isAdmin,
              activeThumbColor: pcdfGold,
              contentPadding: EdgeInsets.zero,
              onChanged: (value) {
                setState(() => _isAdmin = value);
              },
            ),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: pcdfGold,
                  foregroundColor: Colors.white,
                  elevation: 0,
                ),
                child: _saving
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(
                        (_isEditing ? 'SALVAR ALTERAÇÕES' : 'CADASTRAR USUÁRIO').toUpperCase(),
                        style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2),
                      ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.bold,
        color: Colors.grey,
        letterSpacing: 1.2,
      ),
    );
  }
}
