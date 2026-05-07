import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_client.dart';

class SeizureRegistrationScreen extends StatefulWidget {
  const SeizureRegistrationScreen({
    super.key,
    required this.apiClient,
    required this.operationId,
    required this.seizureRecordId,
    this.suspectId,
    required this.checklist,
  });

  final ApiClient apiClient;
  final int operationId;
  final int seizureRecordId;
  final int? suspectId;
  final Map<String, dynamic> checklist;

  @override
  State<SeizureRegistrationScreen> createState() => _SeizureRegistrationScreenState();
}

class _SeizureRegistrationScreenState extends State<SeizureRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();

  final Map<String, dynamic> _responses = {};
  final Map<String, dynamic> _followups = {};
  final Map<String, TextEditingController> _controllers = {};

  bool _saving = false;
  bool _analyzing = false;

  final List<XFile> _selectedImages = [];
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _initializeControllers();
  }

  void _initializeControllers() {
    final structure = widget.checklist['estrutura_json'] as Map<String, dynamic>?;
    if (structure == null) return;

    final sections = structure['sections'] as List? ?? [];
    for (var sec in sections) {
      final questions = sec['perguntas'] as List? ?? [];
      for (var q in questions) {
        _createControllerForQuestion(q);
      }
    }
  }

  void _createControllerForQuestion(Map<String, dynamic> q, {String? parentId}) {
    final String id = q['id'];
    final String type = q['tipo'] ?? 'shorttext';

    if (type == 'shorttext' || type == 'longtext' || type == 'number') {
      _controllers[id] = TextEditingController();
    }

    if (q['followups'] != null) {
      for (var f in (q['followups'] as List)) {
        _createControllerForQuestion(f, parentId: id);
      }
    }
  }

  @override
  void dispose() {
    for (var c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImages() async {
    if (_selectedImages.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('LIMITE DE 5 FOTOS ATINGIDO')),
      );
      return;
    }

    final List<XFile> images = await _picker.pickMultiImage(limit: 5 - _selectedImages.length);
    if (images.isNotEmpty) {
      setState(() {
        _selectedImages.addAll(images);
      });
    }
  }

  Future<void> _takePhoto() async {
    if (_selectedImages.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('LIMITE DE 5 FOTOS ATINGIDO')),
      );
      return;
    }

    final XFile? photo = await _picker.pickImage(source: ImageSource.camera);
    if (photo != null) {
      setState(() {
        _selectedImages.add(photo);
      });
    }
  }

  Future<void> _analyzeWithAI() async {
    if (_selectedImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ANEXE AO MENOS UMA FOTO PARA ANALISE')),
      );
      return;
    }

    setState(() => _analyzing = true);
    try {
      final result = await widget.apiClient.analyzeSeizureItem(
        structure: widget.checklist['estrutura_json'],
        imagePaths: _selectedImages.map((e) => e.path).toList(),
      );

      if (result.containsKey('respostas')) {
        setState(() {
          final aiRespostas = result['respostas'] as Map<String, dynamic>;
          final aiFollowups = result['followups'] as Map<String, dynamic>? ?? {};

          aiRespostas.forEach((key, value) {
            if (value != null && value.toString().isNotEmpty) {
              _responses[key] = value;
              if (_controllers.containsKey(key)) {
                _controllers[key]!.text = value.toString();
              }
            }
          });

          aiFollowups.forEach((parentKey, children) {
            if (children is Map) {
              _followups[parentKey] ??= {};
              children.forEach((childKey, childValue) {
                if (childValue != null && childValue.toString().isNotEmpty) {
                  _followups[parentKey][childKey] = childValue;
                  if (_controllers.containsKey(childKey)) {
                    _controllers[childKey]!.text = childValue.toString();
                  }
                }
              });
            }
          });
        });

        final confidence = result['confidence_level'] ?? 'N/A';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ANALISE CONCLUIDA (CONFIANÇA: $confidence/10)')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ERRO NA ANALISE IA: $e'.toUpperCase())),
      );
    } finally {
      setState(() => _analyzing = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      final payload = {
        "respostas": _responses,
        "followups": _followups,
      };

      await widget.apiClient.createSeizureItem(
        seizureRecordId: widget.seizureRecordId,
        formTemplateId: widget.checklist['id'],
        respostasJson: payload,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ITEM DO AUTO REGISTRADO COM SUCESSO')),
        );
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
        title: const Text('ITEM DO AUTO'),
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
            _buildAISection(pcdfGold),
            const SizedBox(height: 32),
            const Text(
              'DADOS DO ITEM',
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

  Widget _buildAISection(Color gold) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: gold.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: gold.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: Color(0xFFBEA55A), size: 20),
              const SizedBox(width: 8),
              const Text(
                'ASSISTENTE DE IA',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFFBEA55A)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'ANEXE FOTOS DO OBJETO PARA PREENCHIMENTO AUTOMATICO.',
            style: TextStyle(fontSize: 10, color: Colors.grey),
          ),
          const SizedBox(height: 16),
          if (_selectedImages.isNotEmpty)
            SizedBox(
              height: 80,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _selectedImages.length,
                itemBuilder: (context, index) {
                  return Stack(
                    children: [
                      Container(
                        margin: const EdgeInsets.only(right: 8),
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          image: DecorationImage(
                            image: FileImage(File(_selectedImages[index].path)),
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 4,
                        top: 0,
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedImages.removeAt(index)),
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                            child: const Icon(Icons.close, size: 14, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickImages,
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('GALERIA', style: TextStyle(fontSize: 11)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _takePhoto,
                  icon: const Icon(Icons.camera_alt_outlined, size: 18),
                  label: const Text('CAMERA', style: TextStyle(fontSize: 11)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton.icon(
              onPressed: _analyzing || _selectedImages.isEmpty ? null : _analyzeWithAI,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2D3142),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              icon: _analyzing
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.bolt, size: 18),
              label: Text(
                _analyzing ? 'ANALISANDO...' : 'ANALISAR COM IA',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
              ),
            ),
          ),
        ],
      ),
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
        final value = parentId != null ? (_followups[parentId]?[id]) : _responses[id];
        field = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Row(
              children: [
                Radio<String>(
                  value: 'sim',
                  groupValue: value?.toString().toLowerCase(),
                  activeColor: gold,
                  onChanged: (val) {
                    setState(() {
                      if (parentId != null) {
                        (_followups[parentId] ??= {})[id] = val;
                      } else {
                        _responses[id] = val;
                      }
                    });
                  },
                ),
                const Text('SIM', style: TextStyle(fontSize: 12)),
                const SizedBox(width: 16),
                Radio<String>(
                  value: 'nao',
                  groupValue: value?.toString().toLowerCase(),
                  activeColor: gold,
                  onChanged: (val) {
                    setState(() {
                      if (parentId != null) {
                        (_followups[parentId] ??= {})[id] = val;
                      } else {
                        _responses[id] = val;
                        _followups.remove(id);
                      }
                    });
                  },
                ),
                const Text('NÃO', style: TextStyle(fontSize: 12)),
              ],
            ),
            if (value?.toString().toLowerCase() == 'sim' && question['followups'] != null)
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
        final options = (question['opcoes'] as List? ?? []);
        final selectedValue = parentId != null ? (_followups[parentId]?[id]) : _responses[id];

        field = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            ...options.map((opt) {
              return RadioListTile<String>(
                title: Text(opt.toString().toUpperCase(), style: const TextStyle(fontSize: 12)),
                value: opt.toString(),
                groupValue: selectedValue?.toString(),
                activeColor: gold,
                contentPadding: EdgeInsets.zero,
                dense: true,
                onChanged: (val) {
                  setState(() {
                    if (parentId != null) {
                      (_followups[parentId] ??= {})[id] = val;
                    } else {
                      _responses[id] = val;
                    }
                  });
                },
              );
            }).toList(),
          ],
        );
        break;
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
                final currentVal = parentId != null ? (_followups[parentId]?[id]) : _responses[id];
                final isSelected = (currentVal as List? ?? []).contains(opt);

                return ChoiceChip(
                  label: Text(opt.toString().toUpperCase(), style: const TextStyle(fontSize: 10)),
                  selected: isSelected,
                  onSelected: (selected) {
                    setState(() {
                      final list = List<String>.from(currentVal ?? []);
                      if (selected) {
                        list.add(opt);
                      } else {
                        list.remove(opt);
                      }
                      if (parentId != null) {
                        (_followups[parentId] ??= {})[id] = list;
                      } else {
                        _responses[id] = list;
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
        field = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase() + (required ? ' *' : ''), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            TextFormField(
              controller: _controllers[id],
              decoration: InputDecoration(
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                filled: true,
                fillColor: Colors.grey.shade50,
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: required ? (v) => v == null || v.isEmpty ? 'OBRIGATÓRIO' : null : null,
              onChanged: (v) {
                if (parentId != null) {
                  (_followups[parentId] ??= {})[id] = v;
                } else {
                  _responses[id] = v;
                }
              },
              style: const TextStyle(fontSize: 13),
            ),
          ],
        );
        break;
      case 'longtext':
        field = _ResizableLongTextField(
          controller: _controllers[id]!,
          label: label,
          required: required,
          validator: required ? (v) => v == null || v.isEmpty ? 'OBRIGATÓRIO' : null : null,
          onChanged: (v) {
            if (parentId != null) {
              (_followups[parentId] ??= {})[id] = v;
            } else {
              _responses[id] = v;
            }
          },
        );
        break;
      default: // shorttext
        field = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase() + (required ? ' *' : ''), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            TextFormField(
              controller: _controllers[id],
              decoration: InputDecoration(
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                filled: true,
                fillColor: Colors.grey.shade50,
              ),
              maxLines: 1,
              validator: required ? (v) => v == null || v.isEmpty ? 'OBRIGATÓRIO' : null : null,
              onChanged: (v) {
                if (parentId != null) {
                  (_followups[parentId] ??= {})[id] = v;
                } else {
                  _responses[id] = v;
                }
              },
              style: const TextStyle(fontSize: 13),
            ),
          ],
        );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: field,
    );
  }
}

class _ResizableLongTextField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final bool required;
  final ValueChanged<String> onChanged;
  final FormFieldValidator<String>? validator;

  const _ResizableLongTextField({
    required this.controller,
    required this.label,
    required this.required,
    required this.onChanged,
    this.validator,
  });

  @override
  State<_ResizableLongTextField> createState() => _ResizableLongTextFieldState();
}

class _ResizableLongTextFieldState extends State<_ResizableLongTextField> {
  double _height = 180.0;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label.toUpperCase() + (widget.required ? ' *' : ''),
             style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Container(
          constraints: const BoxConstraints(minHeight: 120, maxHeight: 600),
          height: _height,
          child: Stack(
            children: [
              TextFormField(
                controller: widget.controller,
                expands: true,
                maxLines: null,
                minLines: null,
                textAlignVertical: TextAlignVertical.top,
                decoration: InputDecoration(
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  contentPadding: const EdgeInsets.fromLTRB(12, 16, 12, 36),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                ),
                keyboardType: TextInputType.multiline,
                validator: widget.validator,
                onChanged: widget.onChanged,
                style: const TextStyle(fontSize: 13),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: GestureDetector(
                  onVerticalDragUpdate: (details) {
                    setState(() {
                      _height = (_height + details.delta.dy).clamp(120.0, 600.0);
                    });
                  },
                  child: Container(
                    height: 32,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200.withOpacity(0.8),
                      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
                    ),
                    child: const Icon(Icons.drag_handle, size: 20, color: Colors.grey),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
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
                  title: const Text('NÃO IDENTIFICADO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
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
