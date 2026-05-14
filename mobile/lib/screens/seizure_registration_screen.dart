import 'dart:io';
import 'dart:convert';
import 'package:flutter/gestures.dart';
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
    this.itemToEdit,
    this.readOnly = false,
  });

  final ApiClient apiClient;
  final int operationId;
  final int seizureRecordId;
  final int? suspectId;
  final Map<String, dynamic> checklist;
  final Map<String, dynamic>? itemToEdit;
  final bool readOnly;

  @override
  State<SeizureRegistrationScreen> createState() =>
      _SeizureRegistrationScreenState();
}

class _SeizureRegistrationScreenState extends State<SeizureRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();

  Map<String, dynamic> _responses = {};
  Map<String, dynamic> _followups = {};
  final Map<String, TextEditingController> _controllers = {};
  final TextEditingController _identifierController = TextEditingController();

  bool _saving = false;
  bool _analyzing = false;

  final List<XFile> _selectedImages = [];
  final List<Map<String, dynamic>> _existingAttachments = [];
  final List<int> _attachmentsToRemove = [];
  final ImagePicker _picker = ImagePicker();

  bool get _hasActiveAttachments {
    final activeCount = _existingAttachments
        .where((att) => !_attachmentsToRemove.contains(att['id']))
        .length;
    return activeCount > 0;
  }

  bool get _canAnalyzeWithAI =>
      _selectedImages.isNotEmpty || _hasActiveAttachments;

  @override
  void initState() {
    super.initState();
    _initializeControllers();
    if (widget.itemToEdit != null) {
      _loadExistingData();
    }
  }

  void _loadExistingData() {
    final item = widget.itemToEdit!;
    _identifierController.text = item['identifier']?.toString() ?? '';
    _responses =
        Map<String, dynamic>.from(item['respostas_json']?['respostas'] ?? {});
    _followups =
        Map<String, dynamic>.from(item['respostas_json']?['followups'] ?? {});

    _existingAttachments.addAll(
        (item['attachments'] as List? ?? []).cast<Map<String, dynamic>>());

    _responses.forEach((key, value) {
      if (_controllers.containsKey(key)) {
        _controllers[key]!.text = value.toString();
      }
    });

    _followups.forEach((parentKey, children) {
      if (children is Map) {
        children.forEach((childKey, childValue) {
          if (_controllers.containsKey(childKey)) {
            _controllers[childKey]!.text = childValue.toString();
          }
        });
      }
    });
  }

  void _initializeControllers() {
    final structure =
        widget.checklist['estrutura_json'] as Map<String, dynamic>?;
    if (structure == null) return;

    final sections = structure['sections'] as List? ?? [];
    for (var sec in sections) {
      final questions = sec['perguntas'] as List? ?? [];
      for (var q in questions) {
        _createControllerForQuestion(q);
      }
    }
  }

  void _createControllerForQuestion(Map<String, dynamic> q,
      {String? parentId}) {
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
    if (widget.readOnly) return;
    if (_selectedImages.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('LIMITE DE 5 FOTOS ATINGIDO')),
      );
      return;
    }

    final List<XFile> images = await _picker.pickMultiImage(
      limit: 5 - _selectedImages.length,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 75,
    );
    if (images.isNotEmpty) {
      setState(() {
        _selectedImages.addAll(images);
      });
    }
  }

  Future<void> _takePhoto() async {
    if (widget.readOnly) return;
    if (_selectedImages.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('LIMITE DE 5 FOTOS ATINGIDO')),
      );
      return;
    }

    final XFile? photo = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 75,
    );
    if (photo != null) {
      setState(() {
        _selectedImages.add(photo);
      });
    }
  }

  dynamic _normalizeValue(dynamic val) {
    if (val == null) return null;
    if (val is String) {
      final s = val.toLowerCase().trim();
      if (s == 'não' || s == 'nao') return 'nao';
      if (s == 'sim') return 'sim';
    }
    return val;
  }

  Future<void> _analyzeWithAI() async {
    if (widget.readOnly) return;
    final activeAttachments = _existingAttachments
        .where((att) => !_attachmentsToRemove.contains(att['id']))
        .map((att) => att['id'] as int)
        .toList();

    if (_selectedImages.isEmpty && activeAttachments.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('ANEXE OU SELECIONE AO MENOS UMA FOTO PARA ANALISE')),
      );
      return;
    }

    setState(() => _analyzing = true);
    try {
      // Cria um objeto de contexto com as informações básicas do checklist
      final Map<String, dynamic> aiStructure = {
        'name': widget.checklist['name'],
        'category_name': widget.checklist['category_name'],
        'description': widget.checklist['description'],
        'estrutura_json': widget.checklist['estrutura_json'],
      };

      final result = await widget.apiClient.analyzeSeizureItem(
        structure: aiStructure,
        imagePaths: _selectedImages.map((e) => e.path).toList(),
        attachmentIds: activeAttachments,
      );

      if (result.containsKey('respostas')) {
        setState(() {
          if (result['identifier'] != null &&
              result['identifier'].toString().isNotEmpty) {
            _identifierController.text = result['identifier'].toString();
          }

          final aiRespostas = result['respostas'] as Map<String, dynamic>;
          final aiFollowups =
              result['followups'] as Map<String, dynamic>? ?? {};

          aiRespostas.forEach((key, value) {
            if (value != null && value.toString().isNotEmpty) {
              final normalized = _normalizeValue(value);
              _responses[key] = normalized;
              if (_controllers.containsKey(key)) {
                _controllers[key]!.text = normalized.toString();
              }
            }
          });

          aiFollowups.forEach((parentKey, children) {
            if (children is Map) {
              _followups[parentKey] ??= {};
              children.forEach((childKey, childValue) {
                if (childValue != null && childValue.toString().isNotEmpty) {
                  final normalized = _normalizeValue(childValue);
                  _followups[parentKey][childKey] = normalized;
                  if (_controllers.containsKey(childKey)) {
                    _controllers[childKey]!.text = normalized.toString();
                  }
                }
              });
            }
          });
        });

        final confidence = result['confidence_level'] ?? 'N/A';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('ANALISE CONCLUIDA (CONFIANÇA: $confidence/10)')),
        );
      }
    } catch (e) {
      String errorMessage = 'ERRO NA ANALISE IA: $e';
      final errorStr = e.toString();
      if (errorStr.contains('IA_OVERLOAD')) {
        errorMessage =
            'O SERVIÇO DE IA ESTÁ SOBRECARREGADO. POR FAVOR, AGUARDE ALGUNS SEGUNDOS E TENTE NOVAMENTE.';
      } else if (errorStr.contains('503') || errorStr.contains('UNAVAILABLE')) {
        errorMessage =
            'IA INDISPONÍVEL NO MOMENTO (ALTA DEMANDA). TENTE NOVAMENTE EM BREVE.';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage.toUpperCase()),
          duration: const Duration(seconds: 5),
          backgroundColor: Colors.red.shade900,
        ),
      );
    } finally {
      setState(() => _analyzing = false);
    }
  }

  Future<void> _save() async {
    if (widget.readOnly) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      final payload = {
        "respostas": _responses,
        "followups": _followups,
      };

      if (widget.itemToEdit != null) {
        await widget.apiClient.updateSeizureItem(
          itemId: widget.itemToEdit!['id'],
          identifier: _identifierController.text.trim(),
          respostasJson: payload,
          newImagePaths: _selectedImages.map((e) => e.path).toList(),
          removeAttachmentIds: _attachmentsToRemove,
        );
      } else {
        await widget.apiClient.createSeizureItem(
          seizureRecordId: widget.seizureRecordId,
          formTemplateId: widget.checklist['id'],
          identifier: _identifierController.text.trim(),
          respostasJson: payload,
          imagePaths: _selectedImages.map((e) => e.path).toList(),
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(widget.itemToEdit != null
                  ? 'ITEM ATUALIZADO COM SUCESSO'
                  : 'ITEM DO AUTO REGISTRADO COM SUCESSO')),
        );
        Navigator.pop(context);
        if (widget.itemToEdit == null)
          Navigator.pop(context); // Pop selector too if new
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

  void _updateResponse(String id, dynamic value, {String? parentId}) {
    if (widget.readOnly) return;
    setState(() {
      if (parentId != null) {
        if (value == null) {
          _followups[parentId]?.remove(id);
        } else {
          (_followups[parentId] ??= {})[id] = value;
        }
      } else {
        if (value == null) {
          _responses.remove(id);
          _followups.remove(id);
        } else {
          _responses[id] = value;
        }
      }
    });
  }

  Widget _buildDeselectableRadio({
    required String label,
    required String value,
    required String? groupValue,
    required Color color,
    required ValueChanged<String?> onChanged,
  }) {
    final bool isSelected = value == groupValue;
    return InkWell(
      onTap: () => onChanged(isSelected ? null : value),
      borderRadius: BorderRadius.circular(4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
            color: isSelected ? color : Colors.grey,
            size: 20,
          ),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const pcdfGold = Color(0xFFBEA55A);
    final structure =
        widget.checklist['estrutura_json'] as Map<String, dynamic>?;
    final sections =
        structure != null ? (structure['sections'] as List? ?? []) : [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('ITEM DO AUTO'),
        actions: [
          if (!_saving && !widget.readOnly)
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
              'DADOS DE IDENTIFICAÇÃO',
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                  letterSpacing: 1.2),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _identifierController,
              enabled: !widget.readOnly,
              decoration: const InputDecoration(
                labelText: 'IDENTIFICADOR ÚNICO (IMEI, PLACA, SERIAL)',
                hintText: 'Ex: 350123456789012',
              ),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 32),
            const Text(
              'DADOS DO ITEM',
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                  letterSpacing: 1.2),
            ),
            const SizedBox(height: 16),
            AbsorbPointer(
              absorbing: widget.readOnly,
              child: Column(
                children: sections
                    .map((sec) => _buildSection(sec, pcdfGold))
                    .toList(),
              ),
            ),
            const SizedBox(height: 40),
            if (!widget.readOnly)
              SizedBox(
                height: 54,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: pcdfGold,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  child: _saving
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('FINALIZAR REGISTRO',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, letterSpacing: 1.1)),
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
              const Icon(Icons.auto_awesome,
                  color: Color(0xFFBEA55A), size: 20),
              const SizedBox(width: 8),
              const Text(
                'ASSISTENTE DE IA',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: Color(0xFFBEA55A)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'ANEXE FOTOS DO OBJETO PARA PREENCHIMENTO AUTOMATICO E REGISTRO.',
            style: TextStyle(fontSize: 10, color: Colors.grey),
          ),
          const SizedBox(height: 16),
          if (_selectedImages.isNotEmpty || _existingAttachments.isNotEmpty)
            SizedBox(
              height: 80,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  ..._existingAttachments.map((att) {
                    final id = att['id'] as int;
                    final isRemoved = _attachmentsToRemove.contains(id);
                    if (isRemoved) return const SizedBox.shrink();

                    final String fileUrl = att['file'].toString();
                    final String imageUrl = fileUrl.startsWith('http')
                        ? fileUrl
                        : '${widget.apiClient.baseUrl}$fileUrl';

                    return Stack(
                      children: [
                        Container(
                          margin: const EdgeInsets.only(right: 8),
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            image: DecorationImage(
                              image: NetworkImage(imageUrl),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        Positioned(
                          right: 4,
                          top: 0,
                          child: GestureDetector(
                            onTap: widget.readOnly
                                ? null
                                : () => setState(
                                    () => _attachmentsToRemove.add(id)),
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle),
                              child: const Icon(Icons.delete_forever,
                                  size: 14, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    );
                  }),
                  ..._selectedImages.asMap().entries.map((entry) {
                    final index = entry.key;
                    final file = entry.value;
                    return Stack(
                      children: [
                        Container(
                          margin: const EdgeInsets.only(right: 8),
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            image: DecorationImage(
                              image: FileImage(File(file.path)),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        Positioned(
                          right: 4,
                          top: 0,
                          child: GestureDetector(
                            onTap: widget.readOnly
                                ? null
                                : () => setState(
                                    () => _selectedImages.removeAt(index)),
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                  color: Colors.red, shape: BoxShape.circle),
                              child: const Icon(Icons.close,
                                  size: 14, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    );
                  }),
                ],
              ),
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: widget.readOnly ? null : _pickImages,
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('GALERIA', style: TextStyle(fontSize: 11)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: widget.readOnly ? null : _takePhoto,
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
              onPressed: widget.readOnly || _analyzing || !_canAnalyzeWithAI
                  ? null
                  : _analyzeWithAI,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2D3142),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              icon: _analyzing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.bolt, size: 18),
              label: Text(
                _analyzing ? 'ANALISANDO...' : 'ANALISAR COM IA',
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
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
        if (section['descricao'] != null &&
            section['descricao'].toString().isNotEmpty)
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

  Widget _buildQuestion(Map<String, dynamic> question, Color gold,
      {String? parentId}) {
    final String type = question['tipo'] ?? 'shorttext';
    final String label = question['titulo'] ?? '';
    final bool required = question['obrigatoria'] == true;
    final String id = question['id'] ?? '';

    switch (type) {
      case 'yesno':
        final value =
            parentId != null ? (_followups[parentId]?[id]) : _responses[id];
        final String? currentVal = value?.toString().toLowerCase();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(),
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Row(
              children: [
                _buildDeselectableRadio(
                  label: 'SIM',
                  value: 'sim',
                  groupValue: currentVal,
                  color: gold,
                  onChanged: (val) =>
                      _updateResponse(id, val, parentId: parentId),
                ),
                const SizedBox(width: 16),
                _buildDeselectableRadio(
                  label: 'NÃO',
                  value: 'nao',
                  groupValue: currentVal,
                  color: gold,
                  onChanged: (val) {
                    _updateResponse(id, val, parentId: parentId);
                    if (val == null || val == 'nao') _followups.remove(id);
                  },
                ),
              ],
            ),
            if (currentVal == 'sim' && question['followups'] != null)
              Padding(
                padding: const EdgeInsets.only(left: 16, top: 8),
                child: Column(
                  children: (question['followups'] as List)
                      .map((f) => _buildQuestion(f, gold, parentId: id))
                      .toList(),
                ),
              ),
            const SizedBox(height: 16),
          ],
        );

      case 'singlechoice':
        final options = (question['opcoes'] as List? ?? []);
        final selectedValue =
            parentId != null ? (_followups[parentId]?[id]) : _responses[id];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(),
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            ...options.map((opt) {
              final isSelected = selectedValue?.toString() == opt.toString();
              return ListTile(
                title: Text(opt.toString().toUpperCase(),
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.normal)),
                leading: Icon(
                  isSelected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: isSelected ? gold : Colors.grey,
                  size: 20,
                ),
                contentPadding: EdgeInsets.zero,
                dense: true,
                onTap: () => _updateResponse(
                    id, isSelected ? null : opt.toString(),
                    parentId: parentId),
              );
            }).toList(),
            const SizedBox(height: 16),
          ],
        );

      case 'multiplechoice':
        final options = (question['opcoes'] as List? ?? []);
        final currentRawVal =
            parentId != null ? (_followups[parentId]?[id]) : _responses[id];
        final List<dynamic> currentVal =
            currentRawVal is List ? currentRawVal : [];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(),
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: options.map((opt) {
                final isSelected = currentVal.contains(opt);

                return ChoiceChip(
                  label: Text(opt.toString().toUpperCase(),
                      style: const TextStyle(fontSize: 10)),
                  selected: isSelected,
                  onSelected: (selected) {
                    final list = List<String>.from(currentVal);
                    if (selected) {
                      list.add(opt);
                    } else {
                      list.remove(opt);
                    }
                    _updateResponse(id, list, parentId: parentId);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
          ],
        );

      case 'number':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase() + (required ? ' *' : ''),
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            TextFormField(
              controller: _controllers[id],
              decoration: InputDecoration(
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                filled: true,
                fillColor: Colors.grey.shade50,
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: required
                  ? (v) => v == null || v.isEmpty ? 'OBRIGATÓRIO' : null
                  : null,
              onChanged: (v) => _updateResponse(id, v, parentId: parentId),
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 16),
          ],
        );

      case 'pattern':
        final value =
            parentId != null ? (_followups[parentId]?[id]) : _responses[id];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase() + (required ? ' *' : ''),
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            Center(
              child: _PatternLockField(
                initialValue: value?.toString(),
                onChanged: (v) => _updateResponse(id, v, parentId: parentId),
                color: gold,
              ),
            ),
            const SizedBox(height: 24),
          ],
        );

      case 'longtext':
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: _ResizableLongTextField(
            controller: _controllers[id]!,
            label: label,
            required: required,
            validator: required
                ? (v) => v == null || v.isEmpty ? 'OBRIGATÓRIO' : null
                : null,
            onChanged: (v) => _updateResponse(id, v, parentId: parentId),
          ),
        );

      default: // shorttext
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase() + (required ? ' *' : ''),
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            TextFormField(
              controller: _controllers[id],
              decoration: InputDecoration(
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                filled: true,
                fillColor: Colors.grey.shade50,
              ),
              maxLines: 1,
              validator: required
                  ? (v) => v == null || v.isEmpty ? 'OBRIGATÓRIO' : null
                  : null,
              onChanged: (v) => _updateResponse(id, v, parentId: parentId),
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 16),
          ],
        );
    }
  }
}

class _PatternLockField extends StatefulWidget {
  final String? initialValue;
  final ValueChanged<String?> onChanged;
  final Color color;

  const _PatternLockField({
    this.initialValue,
    required this.onChanged,
    required this.color,
  });

  @override
  State<_PatternLockField> createState() => _PatternLockFieldState();
}

class _PatternLockFieldState extends State<_PatternLockField> {
  List<int> _selectedIndices = [];
  Offset? _lastDragPoint;
  ScrollHoldController? _scrollHoldController;

  @override
  void initState() {
    super.initState();
    if (widget.initialValue != null && widget.initialValue!.isNotEmpty) {
      _selectedIndices =
          widget.initialValue!.split('-').map(int.parse).toList();
    }
  }

  List<Offset> _buildCenters(double size) {
    final double cellSize = size / 3;
    return List<Offset>.generate(9, (int i) {
      return Offset(
        (i % 3) * cellSize + cellSize / 2,
        (i ~/ 3) * cellSize + cellSize / 2,
      );
    });
  }

  double _distancePointToSegment(Offset p, Offset a, Offset b) {
    final Offset ab = b - a;
    final double ab2 = ab.dx * ab.dx + ab.dy * ab.dy;
    if (ab2 == 0) return (p - a).distance;
    final double t =
        (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / ab2).clamp(0.0, 1.0);
    final Offset projection = Offset(a.dx + ab.dx * t, a.dy + ab.dy * t);
    return (p - projection).distance;
  }

  double _progressOnSegment(Offset p, Offset a, Offset b) {
    final Offset ab = b - a;
    final double ab2 = ab.dx * ab.dx + ab.dy * ab.dy;
    if (ab2 == 0) return 0.0;
    return (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / ab2)
        .clamp(0.0, 1.0);
  }

  void _notifyPatternChanged() {
    widget.onChanged(_selectedIndices.isEmpty ? null : _selectedIndices.join('-'));
  }

  void _lockParentScroll() {
    _scrollHoldController ??=
        Scrollable.maybeOf(context)?.position.hold(() {});
  }

  void _unlockParentScroll() {
    _scrollHoldController?.cancel();
    _scrollHoldController = null;
  }

  void _addIndex(int index) {
    if (_selectedIndices.contains(index)) return;
    setState(() => _selectedIndices.add(index));
    _notifyPatternChanged();
  }

  void _processDragSegment(Offset from, Offset to, double size) {
    final centers = _buildCenters(size);
    final double hitRadius = (size / 3) * 0.36;

    final candidates = <Map<String, dynamic>>[];
    for (int i = 0; i < centers.length; i++) {
      if (_selectedIndices.contains(i)) continue;
      final double distance = _distancePointToSegment(centers[i], from, to);
      if (distance <= hitRadius) {
        candidates.add({
          'index': i,
          'progress': _progressOnSegment(centers[i], from, to),
          'distance': distance,
        });
      }
    }

    candidates.sort((a, b) {
      final int byProgress =
          (a['progress'] as double).compareTo(b['progress'] as double);
      if (byProgress != 0) return byProgress;
      return (a['distance'] as double).compareTo(b['distance'] as double);
    });

    for (final candidate in candidates) {
      _addIndex(candidate['index'] as int);
    }
  }

  Offset _globalToLocal(Offset globalPosition) {
    final RenderBox box = context.findRenderObject()! as RenderBox;
    return box.globalToLocal(globalPosition);
  }

  void _startFromGlobal(Offset globalPosition, double size) {
    _lockParentScroll();
    final Offset local = _globalToLocal(globalPosition);
    _lastDragPoint = local;
    _processDragSegment(local, local, size);
  }

  void _updateFromGlobal(Offset globalPosition, double size) {
    final Offset current = _globalToLocal(globalPosition);
    final Offset previous = _lastDragPoint ?? current;
    _processDragSegment(previous, current, size);
    _lastDragPoint = current;
  }

  void _onPanStart(DragStartDetails details, double size) {
    _startFromGlobal(details.globalPosition, size);
  }

  void _onPanUpdate(DragUpdateDetails details, double size) {
    _updateFromGlobal(details.globalPosition, size);
  }

  void _onPanEnd() {
    _lastDragPoint = null;
    _unlockParentScroll();
  }

  @override
  void dispose() {
    _unlockParentScroll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const double size = 240.0; // Tamanho fixo para a grade
        return Column(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              dragStartBehavior: DragStartBehavior.down,
              onPanDown: (d) => _startFromGlobal(d.globalPosition, size),
              onPanStart: (d) => _onPanStart(d, size),
              onPanUpdate: (d) => _onPanUpdate(d, size),
              onPanEnd: (_) => _onPanEnd(),
              onPanCancel: _onPanEnd,
              onTapDown: (d) => _startFromGlobal(d.globalPosition, size),
              onTapUp: (_) => _onPanEnd(),
              onTapCancel: _onPanEnd,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: CustomPaint(
                  painter: _PatternPainter(
                    indices: _selectedIndices,
                    color: widget.color,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () {
                setState(() => _selectedIndices = []);
                _lastDragPoint = null;
                _notifyPatternChanged();
              },
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('LIMPAR DESENHO',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
              style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            ),
          ],
        );
      },
    );
  }
}

class _PatternPainter extends CustomPainter {
  final List<int> indices;
  final Color color;

  _PatternPainter({required this.indices, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paintCircle = Paint()
      ..color = Colors.grey.shade400
      ..style = PaintingStyle.fill;

    final paintSelected = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final paintLine = Paint()
      ..color = color.withOpacity(0.5)
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round;

    final double cellSize = size.width / 3;

    // Desenha os 9 pontos
    for (int i = 0; i < 9; i++) {
      final double x = (i % 3) * cellSize + cellSize / 2;
      final double y = (i ~/ 3) * cellSize + cellSize / 2;
      final Offset center = Offset(x, y);

      final int orderIndex = indices.indexOf(i);
      final bool isSelected = orderIndex != -1;

      canvas.drawCircle(center, isSelected ? 12 : 6,
          isSelected ? paintSelected : paintCircle);

      // Se selecionado, desenha o número da ordem
      if (isSelected) {
        final textPainter = TextPainter(
          text: TextSpan(
            text: '${orderIndex + 1}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
          textDirection: TextDirection.ltr,
        );
        textPainter.layout();
        textPainter.paint(
            canvas,
            Offset(center.dx - textPainter.width / 2,
                center.dy - textPainter.height / 2));
      }
    }

    // Desenha as linhas de conexão
    if (indices.length > 1) {
      for (int i = 0; i < indices.length - 1; i++) {
        final int startIdx = indices[i];
        final int endIdx = indices[i + 1];

        final Offset start = Offset(
          (startIdx % 3) * cellSize + cellSize / 2,
          (startIdx ~/ 3) * cellSize + cellSize / 2,
        );
        final Offset end = Offset(
          (endIdx % 3) * cellSize + cellSize / 2,
          (endIdx ~/ 3) * cellSize + cellSize / 2,
        );

        canvas.drawLine(start, end, paintLine);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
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
  State<_ResizableLongTextField> createState() =>
      _ResizableLongTextFieldState();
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
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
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
                      _height =
                          (_height + details.delta.dy).clamp(120.0, 600.0);
                    });
                  },
                  child: Container(
                    height: 32,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200.withOpacity(0.8),
                      borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(8)),
                    ),
                    child: const Icon(Icons.drag_handle,
                        size: 20, color: Colors.grey),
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
            decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(height: 24),
          const Text(
            'SELECIONAR ALVO VINCULADO',
            style: TextStyle(
                fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 1.1),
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
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none),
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
                  leading: const CircleAvatar(
                      backgroundColor: Colors.grey,
                      child: Icon(Icons.person_outline, color: Colors.white)),
                  title: const Text('NÃO IDENTIFICADO',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  trailing: widget.selectedId == null
                      ? const Icon(Icons.check_circle, color: pcdfGold)
                      : null,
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
                    title: Text(s['name'].toString().toUpperCase(),
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13)),
                    subtitle: Text(
                      '${s['nickname'] ?? 'SEM APELIDO'} • ${s['cpf'] ?? 'SEM DOCUMENTO'}'
                          .toUpperCase(),
                      style: const TextStyle(fontSize: 10, color: Colors.grey),
                    ),
                    trailing: isSelected
                        ? const Icon(Icons.check_circle, color: pcdfGold)
                        : null,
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
