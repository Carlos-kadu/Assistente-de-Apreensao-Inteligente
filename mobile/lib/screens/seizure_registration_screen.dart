import 'package:flutter/material.dart';
import '../services/api_client.dart';

class SeizureRegistrationScreen extends StatefulWidget {
  const SeizureRegistrationScreen({
    super.key,
    required this.apiClient,
    required this.operationId,
    this.suspectId,
    required this.checklist,
  });

  final ApiClient apiClient;
  final int operationId;
  final int? suspectId;
  final Map<String, dynamic> checklist;

  @override
  State<SeizureRegistrationScreen> createState() => _SeizureRegistrationScreenState();
}

class _SeizureRegistrationScreenState extends State<SeizureRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();

  final Map<String, dynamic> _responses = {};
  final Map<String, dynamic> _followups = {};
  bool _saving = false;
  int? _selectedSuspectId;
  List<Map<String, dynamic>> _suspects = [];
  bool _loadingSuspects = false;

  @override
  void initState() {
    super.initState();
    _selectedSuspectId = widget.suspectId;
    if (_selectedSuspectId == null) {
      _fetchSuspects();
    }
  }

  Future<void> _fetchSuspects() async {
    setState(() => _loadingSuspects = true);
    try {
      final data = await widget.apiClient.listSuspects(operationId: widget.operationId);
      setState(() {
        _suspects = data;
        _loadingSuspects = false;
      });
    } catch (e) {
      setState(() => _loadingSuspects = false);
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      final payload = {
        "respostas": _responses,
        "followups": _followups,
      };

      await widget.apiClient.createSeizureRecord(
        operationId: widget.operationId,
        suspectId: _selectedSuspectId,
        formTemplateId: widget.checklist['id'],
        respostasJson: payload,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('AUTO DE APREENSÃO REGISTRADO COM SUCESSO')),
        );
        // Pop back to the details screen (pop selector and this screen)
        Navigator.pop(context);
        Navigator.pop(context);
      }
    } catch (e) {
      setState(() => _saving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ERRO AO SALVAR: $e'.toUpperCase())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);
    final structure = widget.checklist['estrutura_json'] as Map<String, dynamic>?;
    final sections = structure != null ? (structure['sections'] as List? ?? []) : [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('AUTO DE APREENSÃO'),
        actions: [
          if (!_saving)
            IconButton(
              icon: const Icon(Icons.check),
              onPressed: _save,
            )
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text(
              'IDENTIFICAÇÃO DO ALVO',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.2),
            ),
            const SizedBox(height: 16),
            if (_loadingSuspects)
              const Center(child: CircularProgressIndicator())
            else
              _buildSuspectSelector(pcdfGold),
            const SizedBox(height: 32),
            const Text(
              'DADOS DO AUTO',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.2),
            ),
            const SizedBox(height: 16),
            ...sections.map((sec) => _buildSection(sec, pcdfGold)),
            const SizedBox(height: 40),
            SizedBox(
              height: 54,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: pcdfGold,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: _saving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('FINALIZAR REGISTRO', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1)),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildSuspectSelector(Color gold) {
    final selectedSuspect = _selectedSuspectId == null
        ? null
        : _suspects.firstWhere((s) => s['id'] == _selectedSuspectId, orElse: () => {});

    final String displayText = selectedSuspect != null
        ? selectedSuspect['name'].toString().toUpperCase()
        : 'NÃO IDENTIFICADO / OUTRO';

    return InkWell(
      onTap: widget.suspectId != null ? null : _showSuspectSelectionSheet,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade400),
          borderRadius: BorderRadius.circular(4),
          color: widget.suspectId != null ? Colors.grey.shade50 : null,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SUSPEITO / ALVO VINCULADO',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    displayText,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
            if (widget.suspectId == null)
              Icon(Icons.search, color: gold, size: 20),
          ],
        ),
      ),
    );
  }

  void _showSuspectSelectionSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return _SuspectSelectionSheet(
          suspects: _suspects,
          selectedId: _selectedSuspectId,
          onSelected: (id) {
            setState(() => _selectedSuspectId = id);
          },
        );
      },
    );
  }

  Widget _buildSection(Map<String, dynamic> section, Color gold) {
    final questions = (section['perguntas'] as List? ?? []);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            (section['titulo'] ?? 'SEÇÃO').toString().toUpperCase(),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ),
        if (section['descricao'] != null && section['descricao'].toString().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 4),
            child: Text(
              section['descricao'].toString().toUpperCase(),
              style: const TextStyle(fontSize: 10, color: Colors.grey),
            ),
          ),
        const SizedBox(height: 16),
        ...questions.map((q) => _buildQuestion(q, gold)),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildQuestion(Map<String, dynamic> question, Color gold, {String? parentId}) {
    final String type = question['tipo'] ?? 'shorttext';
    final String label = question['titulo'] ?? '';
    final bool required = question['obrigatoria'] == true;
    final String id = question['id'] ?? '';

    Widget field;

    switch (type) {
      case 'yesno':
        field = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(label.toUpperCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
                Switch(
                  value: _responses[id] == 'sim',
                  activeColor: gold,
                  onChanged: (val) {
                    setState(() {
                      _responses[id] = val ? 'sim' : 'nao';
                      if (!val) _followups.remove(id);
                    });
                  },
                ),
              ],
            ),
            if (_responses[id] == 'sim' && question['followups'] != null)
              Padding(
                padding: const EdgeInsets.only(left: 16, top: 8),
                child: Column(
                  children: (question['followups'] as List).map((f) => _buildQuestion(f, gold, parentId: id)).toList(),
                ),
              ),
          ],
        );
        break;
      case 'singlechoice':
      case 'multiplechoice':
        final options = (question['opcoes'] as List? ?? []);
        field = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: options.map((opt) {
                final currentSource = parentId != null
                    ? (_followups[parentId] ??= {})
                    : _responses;

                final isSelected = type == 'singlechoice'
                    ? currentSource[id] == opt
                    : (currentSource[id] as List? ?? []).contains(opt);

                return ChoiceChip(
                  label: Text(opt.toString().toUpperCase(), style: const TextStyle(fontSize: 10)),
                  selected: isSelected,
                  onSelected: (selected) {
                    setState(() {
                      final target = parentId != null
                          ? (_followups[parentId] ??= {})
                          : _responses;

                      if (type == 'singlechoice') {
                        target[id] = selected ? opt : null;
                      } else {
                        final list = List<String>.from(target[id] ?? []);
                        if (selected) {
                          list.add(opt);
                        } else {
                          list.remove(opt);
                        }
                        target[id] = list;
                      }
                    });
                  },
                );
              }).toList(),
            ),
          ],
        );
        break;
      case 'number':
        field = TextFormField(
          decoration: InputDecoration(labelText: label.toUpperCase() + (required ? ' *' : '')),
          keyboardType: TextInputType.number,
          validator: required ? (v) => v == null || v.isEmpty ? 'OBRIGATÓRIO' : null : null,
          onChanged: (v) {
            if (parentId != null) {
              (_followups[parentId] ??= {})[id] = v;
            } else {
              _responses[id] = v;
            }
          },
          style: const TextStyle(fontSize: 13),
        );
        break;
      default: // shorttext, longtext
        field = TextFormField(
          decoration: InputDecoration(labelText: label.toUpperCase() + (required ? ' *' : '')),
          maxLines: type == 'longtext' ? 3 : 1,
          validator: required ? (v) => v == null || v.isEmpty ? 'OBRIGATÓRIO' : null : null,
          onChanged: (v) {
            if (parentId != null) {
              (_followups[parentId] ??= {})[id] = v;
            } else {
              _responses[id] = v;
            }
          },
          style: const TextStyle(fontSize: 13),
        );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: field,
    );
  }
}

class _SuspectSelectionSheet extends StatefulWidget {
  final List<Map<String, dynamic>> suspects;
  final int? selectedId;
  final Function(int?) onSelected;

  const _SuspectSelectionSheet({
    required this.suspects,
    this.selectedId,
    required this.onSelected,
  });

  @override
  State<_SuspectSelectionSheet> createState() => _SuspectSelectionSheetState();
}

class _SuspectSelectionSheetState extends State<_SuspectSelectionSheet> {
  late List<Map<String, dynamic>> _filteredSuspects;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _filteredSuspects = widget.suspects;
  }

  void _filter(String query) {
    setState(() {
      _filteredSuspects = widget.suspects.where((s) {
        final name = (s['name'] ?? '').toString().toLowerCase();
        final nickname = (s['nickname'] ?? '').toString().toLowerCase();
        final cpf = (s['cpf'] ?? '').toString().toLowerCase();
        final q = query.toLowerCase();
        return name.contains(q) || nickname.contains(q) || cpf.contains(q);
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 24),
          const Text(
            'SELECIONAR ALVO VINCULADO',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 1.1),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _searchController,
            onChanged: _filter,
            decoration: InputDecoration(
              hintText: 'BUSCAR POR NOME, APELIDO OU CPF...',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.grey.shade100,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView(
              children: [
                ListTile(
                  onTap: () {
                    widget.onSelected(null);
                    Navigator.pop(context);
                  },
                  leading: const CircleAvatar(backgroundColor: Colors.grey, child: Icon(Icons.person_outline, color: Colors.white)),
                  title: const Text('NÃO IDENTIFICADO / OUTRO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  trailing: widget.selectedId == null ? const Icon(Icons.check_circle, color: pcdfGold) : null,
                ),
                const Divider(),
                ..._filteredSuspects.map((s) {
                  final bool isSelected = widget.selectedId == s['id'];
                  return ListTile(
                    onTap: () {
                      widget.onSelected(s['id'] as int);
                      Navigator.pop(context);
                    },
                    leading: CircleAvatar(
                      backgroundColor: pcdfGold.withOpacity(0.1),
                      child: const Icon(Icons.person, color: pcdfGold),
                    ),
                    title: Text(s['name'].toString().toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    subtitle: Text(
                      '${s['nickname'] ?? 'SEM APELIDO'} • ${s['cpf'] ?? 'SEM DOCUMENTO'}'.toUpperCase(),
                      style: const TextStyle(fontSize: 10, color: Colors.grey),
                    ),
                    trailing: isSelected ? const Icon(Icons.check_circle, color: pcdfGold) : null,
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
