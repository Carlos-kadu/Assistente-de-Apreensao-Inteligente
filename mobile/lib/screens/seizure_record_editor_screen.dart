import 'package:flutter/material.dart';

import '../services/api_client.dart';
import 'seizure_checklist_selector_screen.dart';
import 'suspect_registration_screen.dart';

class SeizureRecordEditorScreen extends StatefulWidget {
  const SeizureRecordEditorScreen({
    super.key,
    required this.apiClient,
    this.seizureRecordId,
    this.operationId,
    this.initialSuspectId,
  });

  final ApiClient apiClient;
  final int? seizureRecordId;
  final int? operationId;
  final int? initialSuspectId;

  @override
  State<SeizureRecordEditorScreen> createState() => _SeizureRecordEditorScreenState();
}

class _SeizureRecordEditorScreenState extends State<SeizureRecordEditorScreen> {
  Map<String, dynamic>? _record;
  bool _loading = true;
  bool _savingRecord = false;
  List<Map<String, dynamic>> _suspects = [];
  bool _loadingSuspects = false;
  String _suspectQuery = '';
  int? _draftSuspectId;

  @override
  void initState() {
    super.initState();
    _draftSuspectId = widget.initialSuspectId;
    if (widget.seizureRecordId == null) {
      _loading = false;
      if (_draftSuspectId != null) {
        _fetchSuspects();
      }
    } else {
      _fetchRecord();
    }
  }

  Future<void> _fetchRecord() async {
    final seizureRecordId = widget.seizureRecordId ?? (_record != null ? _record!['id'] as int : null);
    if (seizureRecordId == null) return;
    setState(() => _loading = true);
    try {
      final record = await widget.apiClient.getSeizureRecord(seizureRecordId);
      if (!mounted) return;
      setState(() {
        _record = record;
        _draftSuspectId = record['suspect'] as int?;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ERRO AO CARREGAR AUTO: $e'.toUpperCase())),
      );
    }
  }

  Future<void> _fetchRecordById(int id) async {
    setState(() => _loading = true);
    try {
      final record = await widget.apiClient.getSeizureRecord(id);
      if (!mounted) return;
      setState(() {
        _record = record;
        _draftSuspectId = record['suspect'] as int?;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ERRO AO ATUALIZAR AUTO: $e'.toUpperCase())),
      );
    }
  }

  Future<int?> _ensureRecordSaved() async {
    if (widget.seizureRecordId != null) return widget.seizureRecordId;
    if (_record != null) return _record!['id'] as int;

    final operationId = widget.operationId;
    if (operationId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('NÃO FOI POSSÍVEL IDENTIFICAR A OPERAÇÃO DO AUTO')),
      );
      return null;
    }

    setState(() => _savingRecord = true);
    try {
      final created = await widget.apiClient.createSeizureRecord(
        operationId: operationId,
        suspectId: _draftSuspectId,
      );
      if (!mounted) return null;
      setState(() {
        _record = created;
        _savingRecord = false;
      });
      return created['id'] as int;
    } catch (e) {
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ERRO AO SALVAR AUTO: $e'.toUpperCase())),
      );
      setState(() => _savingRecord = false);
      return null;
    }
  }

  Future<void> _addItem() async {
    final seizureRecordId = await _ensureRecordSaved();
    if (seizureRecordId == null) return;

    final operationId = (_record?['operation'] as int?) ?? widget.operationId;
    if (operationId == null) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SeizureChecklistSelectorScreen(
          apiClient: widget.apiClient,
          operationId: operationId,
          seizureRecordId: seizureRecordId,
          suspectId: _record?['suspect'] as int? ?? _draftSuspectId,
        ),
      ),
    );

    await _fetchRecordById(seizureRecordId);
  }

  Future<void> _fetchSuspects() async {
    final operationId = (_record?['operation'] as int?) ?? widget.operationId;
    if (operationId == null) return;
    setState(() => _loadingSuspects = true);
    try {
      final data = await widget.apiClient.listSuspects(operationId: operationId);
      if (!mounted) return;
      setState(() {
        _suspects = data;
        _loadingSuspects = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingSuspects = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao carregar suspeitos: $e')));
    }
  }

  Future<void> _saveRecordAndClose() async {
    final id = await _ensureRecordSaved();
    if (id != null && mounted) {
      Navigator.pop(context, _record);
    }
  }

  Future<void> _showSuspectSelectionSheet() async {
    await _fetchSuspects();
    _suspectQuery = '';
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final filtered = _suspects.where((s) {
              if (_suspectQuery.isEmpty) return true;
              final name = (s['name'] ?? '').toString().toLowerCase();
              final nick = (s['nickname'] ?? '').toString().toLowerCase();
              final cpf = (s['cpf'] ?? '').toString().toLowerCase();
              return name.contains(_suspectQuery) || nick.contains(_suspectQuery) || cpf.contains(_suspectQuery);
            }).toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('SELECIONAR ALVO VINCULADO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      TextButton.icon(
                        onPressed: () async {
                          final operationId = (_record?['operation'] as int?) ?? widget.operationId;
                          if (operationId == null) return;

                          final result = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => SuspectRegistrationScreen(
                                operationId: operationId,
                                apiClient: widget.apiClient,
                              ),
                            ),
                          );

                          if (result != null && result is Map<String, dynamic>) {
                            // Add new suspect to local list so header can find the name
                            setState(() {
                              _suspects.insert(0, result);
                            });

                            // New suspect created!
                            if (widget.seizureRecordId == null && _record == null) {
                              setState(() => _draftSuspectId = result['id'] as int);
                              if (!mounted) return;
                              Navigator.pop(context);
                              return;
                            }
                            final id = widget.seizureRecordId ?? _record!['id'];
                            try {
                              await widget.apiClient.updateSeizureRecord(id: id, suspectId: result['id'] as int);
                              if (!mounted) return;
                              Navigator.pop(context);
                              await _fetchRecord();
                            } catch (e) {
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao vincular novo suspeito: $e')));
                            }
                          }
                        },
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('NOVO ALVO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        style: TextButton.styleFrom(foregroundColor: const Color(0xFFBEA55A)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Pesquisar suspeito por nome, apelido ou documento',
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                      ),
                      onChanged: (v) {
                        setModalState(() {
                          _suspectQuery = v.trim().toLowerCase();
                        });
                      },
                    ),
                  ),
                  Expanded(
                    child: _loadingSuspects
                        ? const Center(child: CircularProgressIndicator())
                        : ListView(
                            children: [
                              ListTile(
                                onTap: () async {
                                  if (widget.seizureRecordId == null && _record == null) {
                                    setState(() => _draftSuspectId = null);
                                    Navigator.pop(context);
                                    return;
                                  }
                                  final id = widget.seizureRecordId ?? _record!['id'];
                                  try {
                                    await widget.apiClient.updateSeizureRecord(id: id, clearSuspect: true);
                                    if (!mounted) return;
                                    Navigator.pop(context);
                                    await _fetchRecord();
                                  } catch (e) {
                                    if (!mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao desvincular suspeito: $e')));
                                  }
                                },
                                leading: const CircleAvatar(backgroundColor: Colors.grey, child: Icon(Icons.person_outline, color: Colors.white)),
                                title: const Text('NÃO IDENTIFICADO', style: TextStyle(fontWeight: FontWeight.bold)),
                              ),
                              const Divider(),
                              if (filtered.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 24.0),
                                  child: Center(child: Text('Nenhum suspeito encontrado', style: TextStyle(color: Colors.grey.shade600))),
                                )
                              else
                                ...filtered.map((s) {
                                  return ListTile(
                                    onTap: () async {
                                      if (widget.seizureRecordId == null && _record == null) {
                                        setState(() => _draftSuspectId = s['id'] as int);
                                        Navigator.pop(context);
                                        return;
                                      }
                                      final id = widget.seizureRecordId ?? _record!['id'];
                                      try {
                                        await widget.apiClient.updateSeizureRecord(id: id, suspectId: s['id'] as int);
                                        if (!mounted) return;
                                        Navigator.pop(context);
                                        await _fetchRecord();
                                      } catch (e) {
                                        if (!mounted) return;
                                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao vincular suspeito: $e')));
                                      }
                                    },
                                    leading: CircleAvatar(backgroundColor: Colors.white, child: const Icon(Icons.person, color: Colors.black)),
                                    title: Text(s['name']?.toString().toUpperCase() ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Text('${s['nickname'] ?? 'SEM APELIDO'} • ${s['cpf'] ?? 'SEM DOCUMENTO'}'.toUpperCase(), style: const TextStyle(fontSize: 10, color: Colors.grey)),
                                  );
                                }).toList(),
                            ],
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);
    final items = (_record?['items'] as List? ?? const <dynamic>[]);

    return Scaffold(
      appBar: AppBar(
        title: const Text('AUTO DE APREENSÃO'),
        actions: [
          if (widget.seizureRecordId == null && _record == null)
            TextButton(
              onPressed: _savingRecord ? null : _saveRecordAndClose,
              child: _savingRecord
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('SALVAR RASCUNHO'),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: pcdfGold))
          : _record == null && widget.seizureRecordId != null
              ? const Center(child: Text('AUTO NÃO ENCONTRADO'))
              : Column(
                  children: [
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _fetchRecord,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                          children: [
                            _buildHeader(),
                            const SizedBox(height: 24),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'ITENS DO AUTO (CHECKLISTS)',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.2),
                                ),
                                TextButton.icon(
                                  onPressed: _addItem,
                                  icon: const Icon(Icons.add, size: 16),
                                  label: const Text('ADICIONAR ITEM', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                  style: TextButton.styleFrom(foregroundColor: pcdfGold),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (items.isEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade50,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.grey.shade200, style: BorderStyle.none),
                                ),
                                child: Column(
                                  children: [
                                    Icon(Icons.assignment_outlined, size: 48, color: Colors.grey.shade300),
                                    const SizedBox(height: 16),
                                    Text(
                                      'NENHUM ITEM ADICIONADO AINDA.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(fontWeight: FontWeight.w600, color: Colors.grey.shade500),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'ADICIONE CHECKLISTS PARA COMPOR ESTE AUTO.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(fontSize: 11, color: Colors.grey.shade400),
                                    ),
                                  ],
                                ),
                              )
                            else
                              ...(items.asMap().entries.map((entry) {
                                final index = entry.key + 1;
                                final item = entry.value as Map<String, dynamic>;
                                return _buildItemCard(index, item, pcdfGold);
                              })),
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ),
                    _buildBottomAction(pcdfGold),
                  ],
                ),
    );
  }

  Widget _buildItemCard(int index, Map<String, dynamic> item, Color pcdfGold) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4, offset: const Offset(0, 2)),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: pcdfGold.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                '$index',
                style: TextStyle(fontWeight: FontWeight.bold, color: pcdfGold, fontSize: 12),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${(item['form_name'] ?? 'CHECKLIST').toString().toUpperCase()} (V${item['form_version'] ?? 1})',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'ITEM VINCULADO AO AUTO',
                    style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            const Icon(Icons.check_circle, color: Colors.green, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomAction(Color pcdfGold) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -5)),
        ],
      ),
      child: SafeArea(
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed: _savingRecord ? null : _saveRecordAndClose,
            style: ElevatedButton.styleFrom(
              backgroundColor: pcdfGold,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            child: _savingRecord
                ? const CircularProgressIndicator(color: Colors.white)
                : Text(
                    _record == null ? 'SALVAR AUTO DE APREENSÃO' : 'FINALIZAR EDIÇÃO',
                    style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final record = _record;
    final operationName = record == null
        ? 'NOVA OPERAÇÃO'
        : (record['operation_display'] as Map<String, dynamic>?)?['name']?.toString() ?? 'OPERAÇÃO';

    final suspectName = record == null
        ? (_suspects.isNotEmpty
            ? (_suspects.firstWhere(
                (s) => s['id'] == _draftSuspectId,
                orElse: () => {'name': 'NÃO IDENTIFICADO'},
              )['name']?.toString() ?? 'NÃO IDENTIFICADO')
            : 'NÃO IDENTIFICADO')
        : (record['suspect_display'] as Map<String, dynamic>?)?['name']?.toString() ?? 'NÃO IDENTIFICADO';

    final status = record == null ? 'RASCUNHO' : record['status']?.toString() ?? '-';
    final itemsCount = record == null ? 0 : (record['items'] as List? ?? []).length;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.grey.shade100, Colors.grey.shade50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.folder_open, size: 16, color: Colors.grey),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  operationName.toUpperCase(),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'DETALHES DO AUTO',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          InkWell(
            onTap: _showSuspectSelectionSheet,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.grey.shade100,
                    child: const Icon(Icons.person, color: Colors.grey),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('ALVO VINCULADO', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey.shade500)),
                        const SizedBox(height: 2),
                        Text(suspectName.toUpperCase(), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                  const Icon(Icons.edit, size: 16, color: Colors.grey),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _statusChip(status),
              const SizedBox(width: 8),
              _statusChip('$itemsCount ITENS'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Text(
        label.toUpperCase(),
        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black87),
      ),
    );
  }
}
