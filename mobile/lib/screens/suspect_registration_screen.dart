import 'package:flutter/material.dart';
import '../services/api_client.dart';

class SuspectRegistrationScreen extends StatefulWidget {
  const SuspectRegistrationScreen({
    super.key,
    required this.operationId,
    required this.apiClient,
  });

  final int operationId;
  final ApiClient apiClient;

  @override
  State<SuspectRegistrationScreen> createState() => _SuspectRegistrationScreenState();
}

class _SuspectRegistrationScreenState extends State<SuspectRegistrationScreen> {
  final _nameController = TextEditingController();
  final _nickController = TextEditingController();
  final _cpfController = TextEditingController();
  final _latController = TextEditingController();
  final _lonController = TextEditingController();
  int? _selectedTeamId;
  List<dynamic> _teams = [];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _fetchTeams();
  }

  Future<void> _fetchTeams() async {
    try {
      final op = await widget.apiClient.getOperation(widget.operationId);
      setState(() {
        _teams = op['teams'] ?? [];
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (_nameController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Informe o nome do suspeito')));
      return;
    }

    setState(() => _saving = true);
    try {
      await widget.apiClient.createSuspectWithResult(
        operationId: widget.operationId,
        teamId: _selectedTeamId,
        name: _nameController.text,
        nickname: _nickController.text,
        cpf: _cpfController.text,
        latitude: double.tryParse(_latController.text),
        longitude: double.tryParse(_lonController.text),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() => _saving = false);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao salvar: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Cadastrar Suspeito'),
        actions: [
          if (_saving)
            const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator(color: Colors.white)))
          else
            IconButton(onPressed: _save, icon: const Icon(Icons.check)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSectionTitle('Dados Identificatórios', Icons.person),
                  const SizedBox(height: 16),
                  TextField(controller: _nameController, decoration: const InputDecoration(labelText: 'Nome Completo', border: OutlineInputBorder())),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: _nickController, decoration: const InputDecoration(labelText: 'Apelido', border: OutlineInputBorder()))),
                      const SizedBox(width: 12),
                      Expanded(child: TextField(controller: _cpfController, decoration: const InputDecoration(labelText: 'CPF', border: OutlineInputBorder()))),
                    ],
                  ),
                  const SizedBox(height: 32),
                  _buildSectionTitle('Localização (Mapa)', Icons.map_outlined),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: _latController, decoration: const InputDecoration(labelText: 'Latitude', border: OutlineInputBorder()), keyboardType: TextInputType.number)),
                      const SizedBox(width: 12),
                      Expanded(child: TextField(controller: _lonController, decoration: const InputDecoration(labelText: 'Longitude', border: OutlineInputBorder()), keyboardType: TextInputType.number)),
                    ],
                  ),
                  const SizedBox(height: 32),
                  _buildSectionTitle('Alocação de Equipe', Icons.groups_outlined),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int?>(
                    value: _selectedTeamId,
                    decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Selecione uma equipe (Opcional)'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Permanecer sem equipe')),
                      ..._teams.map((t) => DropdownMenuItem<int>(value: t['id'], child: Text(t['name']))),
                    ],
                    onChanged: (val) => setState(() => _selectedTeamId = val),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFFBEA55A), size: 20),
        const SizedBox(width: 8),
        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF2D3142))),
      ],
    );
  }
}
