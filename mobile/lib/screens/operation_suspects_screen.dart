import 'package:flutter/material.dart';
import '../services/api_client.dart';
import 'suspect_registration_screen.dart';
import 'suspect_details_screen.dart';

class OperationSuspectsScreen extends StatefulWidget {
  const OperationSuspectsScreen({super.key, required this.operationId, required this.apiClient});
  final int operationId;
  final ApiClient apiClient;

  @override
  State<OperationSuspectsScreen> createState() => _OperationSuspectsScreenState();
}

class _OperationSuspectsScreenState extends State<OperationSuspectsScreen> {
  List<dynamic> _suspects = [];
  List<dynamic> _teams = [];
  bool _loading = true;
  String _searchQuery = '';
  String _typeFilter = 'Todos';
  String _teamFilter = 'Todas';

  @override
  void initState() {
    super.initState();
    _fetchSuspects();
  }

  Future<void> _fetchSuspects() async {
    setState(() => _loading = true);
    try {
      final op = await widget.apiClient.getOperation(widget.operationId);
      setState(() {
        _suspects = op['operation_suspects'] ?? [];
        _teams = op['teams'] ?? [];
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  Future<void> _deleteSuspect(int id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('REMOVER SUSPEITO', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
        content: const Text('Tem certeza que deseja remover este suspeito?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('CANCELAR', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('REMOVER', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await widget.apiClient.deleteSuspect(id);
        _fetchSuspects();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao remover: $e'.toUpperCase())));
      }
    }
  }

  Future<void> _editSuspect(Map<String, dynamic> suspect) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SuspectRegistrationScreen(
          operationId: widget.operationId,
          apiClient: widget.apiClient,
          suspectToEdit: suspect,
        ),
      ),
    );
    if (result == true) _fetchSuspects();
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

    final filteredSuspects = _suspects.where((s) {
      final matchesSearch = s['name'].toString().toLowerCase().contains(_searchQuery.toLowerCase()) ||
          (s['nickname']?.toString().toLowerCase() ?? '').contains(_searchQuery.toLowerCase()) ||
          (s['cpf']?.toString().toLowerCase() ?? '').contains(_searchQuery.toLowerCase());

      final matchesType = _typeFilter == 'Todos' ||
          (_typeFilter == 'Pessoa Física' && s['type'] == 'PERSON') ||
          (_typeFilter == 'Pessoa Jurídica' && s['type'] == 'COMPANY');

      final matchesTeam = _teamFilter == 'Todas' || s['team_name'] == _teamFilter;

      return matchesSearch && matchesType && matchesTeam;
    }).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'GESTÃO DE SUSPEITOS',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, letterSpacing: 1.2),
        ),
      ),
      body: Column(
        children: [
          const Divider(height: 1),
          // Search Field
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              onChanged: (val) => setState(() => _searchQuery = val),
              decoration: const InputDecoration(
                hintText: 'BUSCAR POR NOME OU CPF/CNPJ...',
                hintStyle: TextStyle(fontSize: 12, letterSpacing: 1.1),
                prefixIcon: Icon(Icons.search, size: 20),
                filled: true,
                fillColor: Color(0xFFF5F5F7),
                contentPadding: EdgeInsets.symmetric(vertical: 0),
              ),
            ),
          ),
          // Filter ExpansionTile
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              leading: const Icon(Icons.filter_list_rounded, size: 20, color: Colors.grey),
              title: const Text('FILTROS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.1)),
              shape: const Border(),
              collapsedShape: const Border(),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _typeFilter,
                          style: const TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.bold),
                          decoration: const InputDecoration(
                            labelText: 'TIPO',
                            labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                          ),
                          items: ['Todos', 'Pessoa Física', 'Pessoa Jurídica']
                              .map((t) => DropdownMenuItem(value: t, child: Text(t.toUpperCase(), style: const TextStyle(fontSize: 11))))
                              .toList(),
                          onChanged: (val) => setState(() => _typeFilter = val!),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _teamFilter,
                          style: const TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.bold),
                          decoration: const InputDecoration(
                            labelText: 'EQUIPE',
                            labelStyle: TextStyle(fontSize: 11, letterSpacing: 1.1),
                          ),
                          items: ['Todas', ..._teams.map((t) => t['name'].toString())]
                              .toSet()
                              .toList()
                              .map((t) => DropdownMenuItem(value: t, child: Text(t.toUpperCase(), style: const TextStyle(fontSize: 11))))
                              .toList(),
                          onChanged: (val) => setState(() => _teamFilter = val!),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFEEEEEE)),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: pcdfGold))
                : RefreshIndicator(
                    onRefresh: _fetchSuspects,
                    child: filteredSuspects.isEmpty
                        ? _buildEmptyState()
                        : ListView.separated(
                            padding: const EdgeInsets.only(bottom: 104),
                            itemCount: filteredSuspects.length,
                            separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFEEEEEE)),
                            itemBuilder: (context, index) {
                              final s = filteredSuspects[index];
                              final isCompany = s['type'] == 'COMPANY';

                              return ListTile(
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => SuspectDetailsScreen(
                                      suspect: s,
                                      apiClient: widget.apiClient,
                                    ),
                                  ),
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                leading: Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF5F5F7),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    isCompany ? Icons.business_outlined : Icons.person_outline,
                                    color: pcdfGold,
                                    size: 24,
                                  ),
                                ),
                                title: Text(
                                  s['name'].toString().toUpperCase(),
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 1.1),
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    '${isCompany ? 'CNPJ' : 'CPF'}: ${s['cpf'] ?? 'N/A'} • ${isCompany ? 'FANTASIA' : 'APELIDO'}: ${s['nickname'] ?? 'N/A'}'.toUpperCase(),
                                    style: const TextStyle(fontSize: 10, color: Colors.grey, height: 1.4),
                                  ),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (s['team_name'] != null)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF5F5F7),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          s['team_name'].toString().toUpperCase(),
                                          style: const TextStyle(
                                            color: Colors.black54,
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 1.0,
                                          ),
                                        ),
                                      ),
                                    const SizedBox(width: 4),
                                    PopupMenuButton<String>(
                                      elevation: 2,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                      onSelected: (val) {
                                        if (val == 'edit') {
                                          _editSuspect(s);
                                        } else if (val == 'delete') {
                                          _deleteSuspect(s['id']);
                                        }
                                      },
                                      itemBuilder: (ctx) => [
                                        const PopupMenuItem(
                                          value: 'edit',
                                          child: Row(
                                            children: [
                                              Icon(Icons.edit_outlined, size: 18),
                                              SizedBox(width: 12),
                                              Text('EDITAR', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                            ],
                                          ),
                                        ),
                                        const PopupMenuItem(
                                          value: 'delete',
                                          child: Row(
                                            children: [
                                              Icon(Icons.delete_outline, color: Colors.red, size: 18),
                                              SizedBox(width: 12),
                                              Text('EXCLUIR', style: TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold)),
                                            ],
                                          ),
                                        ),
                                      ],
                                      icon: const Icon(Icons.more_vert, color: Colors.grey),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        elevation: 2,
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => SuspectRegistrationScreen(
                operationId: widget.operationId,
                apiClient: widget.apiClient,
              ),
            ),
          );
          if (result == true) _fetchSuspects();
        },
        label: const Text('NOVO SUSPEITO', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1)),
        icon: const Icon(Icons.person_add_outlined),
        backgroundColor: pcdfGold,
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: const Color(0xFFF5F5F7),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.person_off_outlined, size: 40, color: Colors.grey[400]),
          ),
          const SizedBox(height: 24),
          const Text(
            'NENHUM SUSPEITO CADASTRADO',
            style: TextStyle(fontSize: 14, color: Colors.grey, fontWeight: FontWeight.bold, letterSpacing: 1.1),
          ),
          const SizedBox(height: 32),
          ElevatedButton.icon(
            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => SuspectRegistrationScreen(
                    operationId: widget.operationId,
                    apiClient: widget.apiClient,
                  ),
                ),
              );
              if (result == true) _fetchSuspects();
            },
            icon: const Icon(Icons.add),
            label: const Text('CADASTRAR PRIMEIRO SUSPEITO', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1)),
          ),
        ],
      ),
    );
  }
}
