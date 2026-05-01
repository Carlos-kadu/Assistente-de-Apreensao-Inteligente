import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api_client.dart';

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

  bool _loadingCategories = true;
  bool _saving = false;
  List<Map<String, dynamic>> _categories = [];
  int? _selectedCategory;
  bool _isDefault = false;
  bool _isBase = false;
  bool _isActive = true;

  final List<SectionModel> _sections = [];

  @override
  void initState() {
    super.initState();
    if (widget.checklistToEdit != null) {
      _nameController.text = widget.checklistToEdit!['name']?.toString() ?? '';
      _descriptionController.text = widget.checklistToEdit!['description']?.toString() ?? '';
      _isDefault = widget.checklistToEdit!['is_default'] == true;
      _isBase = widget.checklistToEdit!['is_base'] == true;
      _isActive = widget.checklistToEdit!['is_active'] ?? true;
      _selectedCategory = widget.checklistToEdit!['category'] as int?;

      final estrutura = widget.checklistToEdit!['estrutura_json'];
      if (estrutura != null && estrutura['sections'] != null) {
        for (var sec in estrutura['sections']) {
          _sections.add(SectionModel.fromJson(sec));
        }
      }
    }

    if (_sections.isEmpty) {
      _addSection();
    }

    _loadCategories();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    for (var sec in _sections) {
      sec.dispose();
    }
    super.dispose();
  }

  void _addSection() {
    setState(() {
      _sections.add(SectionModel(id: 'sec_${DateTime.now().millisecondsSinceEpoch}'));
    });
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

    final estruturaJson = {
      "version": 1,
      "tipo": _isBase ? "base" : (_selectedCategory != null ? "especifico" : "custom"),
      "herda_base": !_isBase,
      "sections": _sections.map((s) => s.toJson()).toList(),
    };

    if (_sections.isEmpty || _sections.every((s) => s.perguntas.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ADICIONE AO MENOS UMA PERGUNTA AO FORMULÁRIO')),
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
          estruturaJson: estruturaJson,
          isDefault: _isDefault,
          isBase: _isBase,
          isActive: _isActive,
        );
      } else {
        await widget.apiClient.createChecklist(
          categoryId: _selectedCategory,
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim(),
          estruturaJson: estruturaJson,
          isDefault: _isDefault,
          isBase: _isBase,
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
          content: Text('FALHA AO SALVAR CHECKLIST: $error'.toUpperCase()),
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
          (widget.checklistToEdit != null ? 'Editar Checklist' : 'Cadastro de Checklists').toUpperCase(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _saving ? null : _save,
          )
        ],
      ),
      body: _loadingCategories
          ? const Center(child: CircularProgressIndicator(color: pcdfGold))
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  _buildGeneralInfo(pcdfGold),
                  const SizedBox(height: 32),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'CONSTRUTOR DE FORMULÁRIO',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.2),
                      ),
                      TextButton.icon(
                        onPressed: _addSection,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('NOVA SEÇÃO', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                        style: TextButton.styleFrom(foregroundColor: pcdfGold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ..._sections.asMap().entries.map((entry) {
                    return _SectionWidget(
                      section: entry.value,
                      index: entry.key,
                      isFirst: entry.key == 0,
                      isLast: entry.key == _sections.length - 1,
                      onRemove: () => setState(() => _sections.removeAt(entry.key)),
                      onMoveUp: () => setState(() {
                        final s = _sections.removeAt(entry.key);
                        _sections.insert(entry.key - 1, s);
                      }),
                      onMoveDown: () => setState(() {
                        final s = _sections.removeAt(entry.key);
                        _sections.insert(entry.key + 1, s);
                      }),
                      onAddQuestion: () => setState(() {
                        entry.value.perguntas.add(QuestionModel(id: 'q_${DateTime.now().millisecondsSinceEpoch}_${entry.value.perguntas.length}'));
                      }),
                      onUpdate: () => setState(() {}),
                      pcdfGold: pcdfGold,
                    );
                  }),
                  const SizedBox(height: 24),
                  _buildSwitches(pcdfGold),
                  const SizedBox(height: 40),
                  SizedBox(
                    height: 54,
                    child: ElevatedButton(
                      onPressed: _saving ? null : _save,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: pcdfGold,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: _saving
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(widget.checklistToEdit != null ? 'SALVAR ALTERAÇÕES' : 'CADASTRAR CHECKLIST',
                              style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1)),
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
    );
  }

  Widget _buildGeneralInfo(Color pcdfGold) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'INFORMAÇÕES BÁSICAS',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.2),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<int?>(
          value: _selectedCategory,
          style: const TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.bold),
          decoration: const InputDecoration(
            labelText: 'CATEGORIA (OPCIONAL)',
            labelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.1),
          ),
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('SEM CATEGORIA', style: TextStyle(fontSize: 11))),
            ..._categories.map((c) => DropdownMenuItem<int?>(
                  value: c['id'] as int,
                  child: Text((c['name']?.toString() ?? 'CATEGORIA').toUpperCase(), style: const TextStyle(fontSize: 11)),
                )),
          ],
          onChanged: (value) => setState(() => _selectedCategory = value),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _nameController,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          decoration: const InputDecoration(labelText: 'NOME DO CHECKLIST *'),
          validator: (value) => value == null || value.isEmpty ? 'CAMPO OBRIGATÓRIO' : null,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _descriptionController,
          minLines: 2,
          maxLines: 4,
          style: const TextStyle(fontSize: 13),
          decoration: const InputDecoration(labelText: 'DESCRIÇÃO'),
        ),
      ],
    );
  }

  Widget _buildSwitches(Color pcdfGold) {
    return Column(
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeColor: pcdfGold,
          value: _isActive,
          title: const Text('CHECKLIST ATIVO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          onChanged: (value) => setState(() => _isActive = value),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeColor: pcdfGold,
          value: _isBase,
          title: const Text('FORMULÁRIO BASE', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          subtitle: const Text('SELECIONE SE ESTE FOR O FORMULÁRIO COM CAMPOS COMUNS', style: TextStyle(fontSize: 10)),
          onChanged: (value) => setState(() => _isBase = value),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeColor: pcdfGold,
          value: _isDefault,
          title: const Text('CHECKLIST PADRÃO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          onChanged: (value) => setState(() => _isDefault = value),
        ),
      ],
    );
  }
}

class _SectionWidget extends StatelessWidget {
  final SectionModel section;
  final int index;
  final bool isFirst;
  final bool isLast;
  final VoidCallback onRemove;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onAddQuestion;
  final VoidCallback onUpdate;
  final Color pcdfGold;

  const _SectionWidget({
    required this.section,
    required this.index,
    required this.isFirst,
    required this.isLast,
    required this.onRemove,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onAddQuestion,
    required this.onUpdate,
    required this.pcdfGold,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.withOpacity(0.2)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: pcdfGold,
                  child: Text('${index + 1}', style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 8),
                const Text('SEÇÃO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const Spacer(),
                IconButton(icon: const Icon(Icons.arrow_upward, size: 18), onPressed: isFirst ? null : onMoveUp),
                IconButton(icon: const Icon(Icons.arrow_downward, size: 18), onPressed: isLast ? null : onMoveDown),
                IconButton(icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red), onPressed: onRemove),
              ],
            ),
            const Divider(),
            TextFormField(
              controller: section.tituloController,
              decoration: const InputDecoration(labelText: 'TÍTULO DA SEÇÃO', labelStyle: TextStyle(fontSize: 11)),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: section.descricaoController,
              decoration: const InputDecoration(labelText: 'DESCRIÇÃO DA SEÇÃO', labelStyle: TextStyle(fontSize: 11)),
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 16),
            ...section.perguntas.asMap().entries.map((entry) {
              return _QuestionWidget(
                question: entry.value,
                index: entry.key,
                isFirst: entry.key == 0,
                isLast: entry.key == section.perguntas.length - 1,
                onRemove: () {
                  section.perguntas.removeAt(entry.key);
                  onUpdate();
                },
                onMoveUp: () {
                  final q = section.perguntas.removeAt(entry.key);
                  section.perguntas.insert(entry.key - 1, q);
                  onUpdate();
                },
                onMoveDown: () {
                  final q = section.perguntas.removeAt(entry.key);
                  section.perguntas.insert(entry.key + 1, q);
                  onUpdate();
                },
                pcdfGold: pcdfGold,
              );
            }),
            const SizedBox(height: 8),
            Center(
              child: OutlinedButton.icon(
                onPressed: () {
                  onAddQuestion();
                  onUpdate();
                },
                icon: const Icon(Icons.add_comment_outlined, size: 18),
                label: const Text('ADICIONAR PERGUNTA', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                style: OutlinedButton.styleFrom(foregroundColor: pcdfGold, side: BorderSide(color: pcdfGold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuestionWidget extends StatefulWidget {
  final QuestionModel question;
  final int index;
  final bool isFirst;
  final bool isLast;
  final VoidCallback onRemove;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final Color pcdfGold;

  const _QuestionWidget({
    required this.question,
    required this.index,
    required this.isFirst,
    required this.isLast,
    required this.onRemove,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.pcdfGold,
  });

  @override
  State<_QuestionWidget> createState() => _QuestionWidgetState();
}

class _QuestionWidgetState extends State<_QuestionWidget> {
  final _types = [
    {'value': 'shorttext', 'label': 'Texto Curto'},
    {'value': 'longtext', 'label': 'Texto Longo'},
    {'value': 'singlechoice', 'label': 'Escolha Única'},
    {'value': 'multiplechoice', 'label': 'Múltipla Escolha'},
    {'value': 'number', 'label': 'Número'},
    {'value': 'file', 'label': 'Anexo/Foto'},
    {'value': 'yesno', 'label': 'Sim ou Não'},
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.withOpacity(0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('P${widget.index + 1}', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: widget.pcdfGold)),
              const Spacer(),
              IconButton(icon: const Icon(Icons.keyboard_arrow_up, size: 16), onPressed: widget.isFirst ? null : widget.onMoveUp),
              IconButton(icon: const Icon(Icons.keyboard_arrow_down, size: 16), onPressed: widget.isLast ? null : widget.onMoveDown),
              IconButton(icon: const Icon(Icons.close, size: 16, color: Colors.red), onPressed: widget.onRemove),
            ],
          ),
          TextFormField(
            controller: widget.question.tituloController,
            decoration: const InputDecoration(labelText: 'TÍTULO DA PERGUNTA', labelStyle: TextStyle(fontSize: 10)),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String>(
                  value: widget.question.tipo,
                  decoration: const InputDecoration(labelText: 'TIPO', labelStyle: TextStyle(fontSize: 10)),
                  style: const TextStyle(fontSize: 12, color: Colors.black, fontWeight: FontWeight.bold),
                  items: _types.map((t) => DropdownMenuItem(value: t['value'], child: Text(t['label']!.toUpperCase(), style: const TextStyle(fontSize: 10)))).toList(),
                  onChanged: (val) => setState(() => widget.question.tipo = val!),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('OBRIGATÓRIA', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.grey)),
                    Switch(
                      value: widget.question.obrigatoria,
                      activeColor: widget.pcdfGold,
                      onChanged: (val) => setState(() => widget.question.obrigatoria = val),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (widget.question.tipo == 'singlechoice' || widget.question.tipo == 'multiplechoice') ...[
            const SizedBox(height: 12),
            const Text('OPÇÕES', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
            ...widget.question.opcoesControllers.asMap().entries.map((e) {
              return Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: e.value,
                      decoration: InputDecoration(hintText: 'Opção ${e.key + 1}', hintStyle: const TextStyle(fontSize: 11)),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline, size: 16, color: Colors.red),
                    onPressed: () => setState(() => widget.question.opcoesControllers.removeAt(e.key)),
                  ),
                ],
              );
            }),
            TextButton.icon(
              onPressed: () => setState(() => widget.question.opcoesControllers.add(TextEditingController())),
              icon: const Icon(Icons.add, size: 14),
              label: const Text('ADICIONAR OPÇÃO', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
              style: TextButton.styleFrom(foregroundColor: widget.pcdfGold),
            ),
          ],
          if (widget.question.tipo == 'yesno') ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.green.withOpacity(0.05), borderRadius: BorderRadius.circular(4)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('PERGUNTAS SE "SIM"', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.green)),
                      TextButton.icon(
                        onPressed: () => setState(() {
                          widget.question.followups.add(QuestionModel(id: 'fq_${DateTime.now().millisecondsSinceEpoch}'));
                        }),
                        icon: const Icon(Icons.add, size: 14),
                        label: const Text('ADICIONAR', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold)),
                        style: TextButton.styleFrom(foregroundColor: Colors.green),
                      ),
                    ],
                  ),
                  ...widget.question.followups.asMap().entries.map((fEntry) {
                    return _FollowUpWidget(
                      question: fEntry.value,
                      onRemove: () => setState(() => widget.question.followups.removeAt(fEntry.key)),
                      onUpdate: () => setState(() {}),
                      pcdfGold: widget.pcdfGold,
                    );
                  }),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FollowUpWidget extends StatefulWidget {
  final QuestionModel question;
  final VoidCallback onRemove;
  final VoidCallback onUpdate;
  final Color pcdfGold;

  const _FollowUpWidget({required this.question, required this.onRemove, required this.onUpdate, required this.pcdfGold});

  @override
  State<_FollowUpWidget> createState() => _FollowUpWidgetState();
}

class _FollowUpWidgetState extends State<_FollowUpWidget> {
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(border: Border.all(color: Colors.green.withOpacity(0.2)), borderRadius: BorderRadius.circular(4)),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: widget.question.tituloController,
                  decoration: const InputDecoration(labelText: 'TÍTULO DO CAMPO EXTRA', labelStyle: TextStyle(fontSize: 9)),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              IconButton(icon: const Icon(Icons.delete_outline, size: 16, color: Colors.red), onPressed: widget.onRemove),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: widget.question.tipo,
                  decoration: const InputDecoration(labelText: 'TIPO', labelStyle: TextStyle(fontSize: 9)),
                  items: const [
                    DropdownMenuItem(value: 'shorttext', child: Text('TEXTO CURTO', style: TextStyle(fontSize: 9))),
                    DropdownMenuItem(value: 'longtext', child: Text('TEXTO LONGO', style: TextStyle(fontSize: 9))),
                    DropdownMenuItem(value: 'number', child: Text('NÚMERO', style: TextStyle(fontSize: 9))),
                    DropdownMenuItem(value: 'file', child: Text('ANEXO', style: TextStyle(fontSize: 9))),
                    DropdownMenuItem(value: 'singlechoice', child: Text('ESCOLHA ÚNICA', style: TextStyle(fontSize: 9))),
                  ],
                  onChanged: (val) {
                    setState(() => widget.question.tipo = val!);
                    widget.onUpdate();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Column(
                children: [
                  const Text('OBRIG.', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold)),
                  Switch(
                    value: widget.question.obrigatoria,
                    activeColor: Colors.green,
                    onChanged: (val) {
                      setState(() => widget.question.obrigatoria = val);
                      widget.onUpdate();
                    },
                  ),
                ],
              ),
            ],
          ),
          if (widget.question.tipo == 'singlechoice') ...[
            ...widget.question.opcoesControllers.asMap().entries.map((e) {
              return Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: e.value,
                      decoration: InputDecoration(hintText: 'Opção ${e.key + 1}', hintStyle: const TextStyle(fontSize: 10)),
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline, size: 14, color: Colors.red),
                    onPressed: () {
                      setState(() => widget.question.opcoesControllers.removeAt(e.key));
                      widget.onUpdate();
                    },
                  ),
                ],
              );
            }),
            TextButton.icon(
              onPressed: () {
                setState(() => widget.question.opcoesControllers.add(TextEditingController()));
                widget.onUpdate();
              },
              icon: const Icon(Icons.add, size: 12),
              label: const Text('ADICIONAR OPÇÃO', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold)),
              style: TextButton.styleFrom(foregroundColor: Colors.green),
            ),
          ],
        ],
      ),
    );
  }
}

class SectionModel {
  final String id;
  final TextEditingController tituloController;
  final TextEditingController descricaoController;
  final List<QuestionModel> perguntas;

  SectionModel({required this.id, String titulo = '', String descricao = '', List<QuestionModel>? perguntas})
      : tituloController = TextEditingController(text: titulo),
        descricaoController = TextEditingController(text: descricao),
        perguntas = perguntas ?? [];

  void dispose() {
    tituloController.dispose();
    descricaoController.dispose();
    for (var q in perguntas) {
      q.dispose();
    }
  }

  factory SectionModel.fromJson(Map<String, dynamic> json) {
    return SectionModel(
      id: json['id']?.toString() ?? '',
      titulo: json['titulo']?.toString() ?? '',
      descricao: json['descricao']?.toString() ?? '',
      perguntas: (json['perguntas'] as List? ?? []).map((q) => QuestionModel.fromJson(q)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'titulo': tituloController.text,
      'descricao': descricaoController.text,
      'perguntas': perguntas.map((q) => q.toJson()).toList(),
    };
  }
}

class QuestionModel {
  final String id;
  final TextEditingController tituloController;
  String tipo;
  bool obrigatoria;
  final List<TextEditingController> opcoesControllers;
  final List<QuestionModel> followups;

  QuestionModel({
    required this.id,
    String titulo = '',
    this.tipo = 'shorttext',
    this.obrigatoria = false,
    List<String>? opcoes,
    List<QuestionModel>? followups,
  })  : tituloController = TextEditingController(text: titulo),
        opcoesControllers = (opcoes ?? []).map((o) => TextEditingController(text: o)).toList(),
        followups = followups ?? [];

  void dispose() {
    tituloController.dispose();
    for (var c in opcoesControllers) {
      c.dispose();
    }
    for (var f in followups) {
      f.dispose();
    }
  }

  factory QuestionModel.fromJson(Map<String, dynamic> json) {
    return QuestionModel(
      id: json['id']?.toString() ?? '',
      titulo: json['titulo']?.toString() ?? '',
      tipo: json['tipo']?.toString() ?? 'shorttext',
      obrigatoria: json['obrigatoria'] == true,
      opcoes: (json['opcoes'] as List? ?? []).map((e) => e.toString()).toList(),
      followups: (json['followups'] as List? ?? []).map((q) => QuestionModel.fromJson(q)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'titulo': tituloController.text,
      'tipo': tipo,
      'obrigatoria': obrigatoria,
      'opcoes': opcoesControllers.map((c) => c.text).where((t) => t.isNotEmpty).toList(),
      'followups': followups.map((q) => q.toJson()).toList(),
    };
  }
}
