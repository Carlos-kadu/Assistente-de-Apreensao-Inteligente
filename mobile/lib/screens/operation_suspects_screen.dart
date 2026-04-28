import 'package:flutter/material.dart';
import '../services/api_client.dart';
import 'suspect_registration_screen.dart';

class OperationSuspectsScreen extends StatefulWidget {
  const OperationSuspectsScreen({super.key, required this.operationId, required this.apiClient});
  final int operationId;
  final ApiClient apiClient;

  @override
  State<OperationSuspectsScreen> createState() => _OperationSuspectsScreenState();
}

class _OperationSuspectsScreenState extends State<OperationSuspectsScreen> {
  List<dynamic> _suspects = [];
  bool _loading = true;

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

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'SUSPEITOS DA OPERAÇÃO',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 1.2),
        ),
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: pcdfGold))
          : _suspects.isEmpty
              ? _buildEmptyState()
              : ListView.separated(
                  padding: EdgeInsets.zero,
                  itemCount: _suspects.length,
                  separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFEEEEEE)),
                  itemBuilder: (context, index) {
                    final s = _suspects[index];
                    return Container(
                      color: Colors.white,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        leading: Container(
                          width: 48,
                          height: 48,
                          color: (s['type'] == 'COMPANY' ? Colors.blue : Colors.red).withOpacity(0.05),
                          child: Icon(
                            s['type'] == 'COMPANY' ? Icons.business_outlined : Icons.person_outline,
                            color: s['type'] == 'COMPANY' ? Colors.blue[700] : Colors.red[700],
                          ),
                        ),
                        title: Text(
                          s['name'].toString().toUpperCase(),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 1.1),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '${s['type'] == 'COMPANY' ? 'FANTASIA' : 'APELIDO'}: ${s['nickname'] ?? 'N/A'}\n${s['type'] == 'COMPANY' ? 'CNPJ' : 'CPF'}: ${s['cpf'] ?? 'N/A'}'
                                .toUpperCase(),
                            style: const TextStyle(fontSize: 10, color: Colors.grey, height: 1.4),
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (s['team_name'] != null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                color: const Color(0xFFF5F5F7),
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
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        elevation: 0,
        highlightElevation: 0,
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
            color: Colors.grey[100],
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
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFBEA55A),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            ),
          ),
        ],
      ),
    );
  }
}
