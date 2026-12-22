import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'l10n.dart';

class ModelOverrideDialog extends StatefulWidget {
  const ModelOverrideDialog({
    super.key,
    required this.modelName,
    required this.schema,
    required this.initialOverride,
  });

  final String modelName;
  final Map<String, dynamic> schema;
  final Map<String, dynamic> initialOverride;

  @override
  State<ModelOverrideDialog> createState() => _ModelOverrideDialogState();
}

class _ModelOverrideDialogState extends State<ModelOverrideDialog> {
  final Map<String, TextEditingController> _controllers = {};
  late final Map<String, dynamic> _overrides;

  TextStyle _mono(BuildContext context) {
    return GoogleFonts.jetBrainsMono(
      textStyle: Theme.of(context).textTheme.bodySmall,
    );
  }

  @override
  void initState() {
    super.initState();
    _overrides = _deepCopy(widget.initialOverride);
    _normalizeOverrides(_overrides);
    _prefillControllers(widget.schema, []);
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.modelOverrideTitle(widget.modelName)),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: _buildFormForSchema(widget.schema, []),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: Text(l10n.modelOverrideCancel),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(_overrides),
          child: Text(l10n.modelOverrideSave),
        ),
      ],
    );
  }

  Widget _buildFormForSchema(Map<String, dynamic> schema, List<String> path) {
    final type = (schema['type'] ?? 'object').toString();
    final required = schema['required'] as List?;
    if (type == 'object') {
      final properties = schema['properties'];
      if (properties is Map && properties.isNotEmpty) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: properties.entries.map((entry) {
            final name = entry.key.toString();
            final value = entry.value;
            final nextPath = [...path, name];
            if (value is Map) {
              final normalized = value.map(
                (key, val) => MapEntry(key.toString(), val),
              );
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildPropertyField(
                  name,
                  normalized,
                  nextPath,
                  required?.contains(name) == true,
                ),
              );
            }
            return const SizedBox.shrink();
          }).toList(),
        );
      }
    }
    return Text(context.l10n.modelOverrideNoProps);
  }

  Widget _buildPropertyField(
    String name,
    Map<String, dynamic> schema,
    List<String> path,
    bool isRequired,
  ) {
    final type = (schema['type'] ?? 'object').toString();
    final format = schema['format']?.toString();
    final enumValues = schema['enum'] as List?;
    final baseLabel = format == null
        ? '$name ($type)'
        : '$name ($type/$format)';
    final label = isRequired ? '$baseLabel *' : baseLabel;

    if (enumValues != null && enumValues.isNotEmpty) {
      return _buildEnumDropdown(label, enumValues, path);
    }

    if (type == 'object') {
      return ExpansionTile(
        title: Text(label),
        childrenPadding: const EdgeInsets.only(left: 12, bottom: 8),
        children: [_buildFormForSchema(schema, path)],
      );
    }

    if (type == 'boolean') {
      final current = _getValueAtPath(path) as bool? ?? false;
      return SwitchListTile(
        title: Text(label),
        value: current,
        onChanged: (value) {
          setState(() => _setValueAtPath(path, value));
        },
      );
    }

    if (type == 'array') {
      return _buildArrayField(label, schema, path);
    }

    final controller = _controllerForPath(path);
    return TextField(
      controller: controller,
      decoration: InputDecoration(labelText: label),
      keyboardType: type == 'integer' || type == 'number'
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      style: _mono(context),
      onChanged: (value) {
        if (value.trim().isEmpty) {
          setState(() => _removePath(path));
          return;
        }
        final parsed = _parseValue(type, value.trim());
        setState(() => _setValueAtPath(path, parsed));
      },
    );
  }

  Widget _buildArrayField(
    String label,
    Map<String, dynamic> schema,
    List<String> path,
  ) {
    final items = schema['items'];
    final itemSchema = items is Map
        ? items.map((key, value) => MapEntry(key.toString(), value))
        : const <String, dynamic>{};
    final list = _getValueAtPath(path);
    final values = list is List ? List<dynamic>.from(list) : <dynamic>[];
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        const SizedBox(height: 6),
        for (var i = 0; i < values.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildArrayItemField(itemSchema, [
                    ...path,
                    i.toString(),
                  ], i),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: () => setState(() => _removeArrayIndex(path, i)),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() => _addArrayItem(path)),
            icon: const Icon(Icons.add),
            label: Text(l10n.modelOverrideAddItem),
          ),
        ),
      ],
    );
  }

  Widget _buildArrayItemField(
    Map<String, dynamic> itemSchema,
    List<String> path,
    int index,
  ) {
    final type = (itemSchema['type'] ?? 'object').toString();
    final format = itemSchema['format']?.toString();
    final enumValues = itemSchema['enum'] as List?;
    final l10n = context.l10n;
    final label = format == null
        ? l10n.modelOverrideItemLabel(index, type)
        : l10n.modelOverrideItemLabelFormat(index, type, format);
    if (enumValues != null && enumValues.isNotEmpty) {
      return _buildEnumDropdown(label, enumValues, path);
    }
    if (type == 'object') {
      return ExpansionTile(
        title: Text(label),
        childrenPadding: const EdgeInsets.only(left: 12, bottom: 8),
        children: [_buildFormForSchema(itemSchema, path)],
      );
    }
    if (type == 'boolean') {
      final current = _getValueAtPath(path) as bool? ?? false;
      return SwitchListTile(
        title: Text(label),
        value: current,
        onChanged: (value) {
          setState(() => _setValueAtPath(path, value));
        },
      );
    }
    final controller = _controllerForPath(path);
    return TextField(
      controller: controller,
      decoration: InputDecoration(labelText: label),
      keyboardType: type == 'integer' || type == 'number'
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      style: _mono(context),
      onChanged: (value) {
        if (value.trim().isEmpty) {
          setState(() => _removePath(path));
          return;
        }
        final parsed = _parseValue(type, value.trim());
        setState(() => _setValueAtPath(path, parsed));
      },
    );
  }

  Widget _buildEnumDropdown(String label, List enumValues, List<String> path) {
    final current = _getValueAtPath(path);
    final normalized = enumValues.map((value) => value.toString()).toList();
    final selected = current?.toString();
    return DropdownButtonFormField<String>(
      initialValue: normalized.contains(selected) ? selected : null,
      decoration: InputDecoration(labelText: label),
      items: normalized
          .map(
            (value) => DropdownMenuItem<String>(
              value: value,
              child: Text(value, style: _mono(context)),
            ),
          )
          .toList(),
      onChanged: (value) {
        if (value == null || value.isEmpty) {
          setState(() => _removePath(path));
          return;
        }
        setState(() => _setValueAtPath(path, value));
      },
    );
  }

  TextEditingController _controllerForPath(List<String> path) {
    final key = path.join('.');
    return _controllers.putIfAbsent(key, () => TextEditingController());
  }

  dynamic _parseValue(String type, String raw) {
    if (type == 'integer') {
      return int.tryParse(raw);
    }
    if (type == 'number') {
      return double.tryParse(raw);
    }
    if (type == 'array' || type == 'object') {
      try {
        return jsonDecode(raw);
      } catch (_) {
        return raw;
      }
    }
    return raw;
  }

  dynamic _getValueAtPath(List<String> path) {
    dynamic current = _overrides;
    for (final segment in path) {
      if (current is Map && current.containsKey(segment)) {
        current = current[segment];
      } else if (current is List) {
        final index = int.tryParse(segment);
        if (index == null || index >= current.length) {
          return null;
        }
        current = current[index];
      } else {
        return null;
      }
    }
    return current;
  }

  void _setValueAtPath(List<String> path, dynamic value) {
    dynamic current = _overrides;
    dynamic parent;
    String? parentKey;
    for (var i = 0; i < path.length - 1; i++) {
      final segment = path[i];
      final nextSegment = path[i + 1];
      if (current is Map<String, dynamic>) {
        final next = current[segment];
        if (next is Map<String, dynamic> || next is List) {
          parent = current;
          parentKey = segment;
          current = next;
          continue;
        }
        final shouldBeList = int.tryParse(nextSegment) != null;
        current[segment] = shouldBeList ? <dynamic>[] : <String, dynamic>{};
        parent = current;
        parentKey = segment;
        current = current[segment];
      } else if (current is List) {
        final replaced = List<dynamic>.from(current);
        if (!identical(replaced, current)) {
          if (parent is Map<String, dynamic> && parentKey != null) {
            parent[parentKey] = replaced;
          } else if (parent is List && parentKey != null) {
            final idx = int.tryParse(parentKey);
            if (idx != null && idx < parent.length) {
              parent[idx] = replaced;
            }
          }
        }
        current = replaced;
        final index = int.tryParse(segment);
        if (index == null) return;
        while (current.length <= index) {
          current.add(null);
        }
        final next = current[index];
        if (next is Map<String, dynamic> || next is List) {
          parent = current;
          parentKey = segment;
          current = next;
          continue;
        }
        final shouldBeList = int.tryParse(nextSegment) != null;
        final created = shouldBeList ? <dynamic>[] : <String, dynamic>{};
        current[index] = created;
        parent = current;
        parentKey = segment;
        current = created;
      }
    }
    final last = path.last;
    if (current is Map<String, dynamic>) {
      current[last] = value;
    } else if (current is List) {
      final index = int.tryParse(last);
      if (index == null) return;
      while (current.length <= index) {
        current.add(null);
      }
      current[index] = value;
    }
  }

  void _removePath(List<String> path) {
    if (path.isEmpty) return;
    final parents = <dynamic>[];
    final keys = <String>[];
    dynamic current = _overrides;
    for (final segment in path.take(path.length - 1)) {
      if (current is Map<String, dynamic>) {
        final next = current[segment];
        if (next is Map<String, dynamic> || next is List) {
          parents.add(current);
          keys.add(segment);
          current = next;
          continue;
        }
        return;
      } else if (current is List) {
        final index = int.tryParse(segment);
        if (index == null || index >= current.length) return;
        final next = current[index];
        if (next is Map<String, dynamic> || next is List) {
          parents.add(current);
          keys.add(segment);
          current = next;
          continue;
        }
        return;
      }
    }
    final last = path.last;
    if (current is Map<String, dynamic>) {
      current.remove(last);
    } else if (current is List) {
      final index = int.tryParse(last);
      if (index == null || index >= current.length) return;
      current.removeAt(index);
    }
    for (var i = parents.length - 1; i >= 0; i--) {
      final parent = parents[i];
      final key = keys[i];
      if (parent is Map<String, dynamic>) {
        final child = parent[key];
        if (child is Map<String, dynamic> && child.isEmpty) {
          parent.remove(key);
        }
      } else if (parent is List) {
        final index = int.tryParse(key);
        if (index != null && index < parent.length) {
          final child = parent[index];
          if (child is Map<String, dynamic> && child.isEmpty) {
            parent[index] = null;
          }
        }
      }
    }
  }

  void _addArrayItem(List<String> path) {
    final list = _getValueAtPath(path);
    if (list is List) {
      final next = List<dynamic>.from(list);
      next.add(null);
      _setValueAtPath(path, next);
      return;
    }
    _setValueAtPath(path, <dynamic>[null]);
  }

  void _removeArrayIndex(List<String> path, int index) {
    final list = _getValueAtPath(path);
    if (list is List && index < list.length) {
      list.removeAt(index);
    }
  }

  void _prefillControllers(Map<String, dynamic> schema, List<String> path) {
    final type = (schema['type'] ?? 'object').toString();
    final existing = _getValueAtPath(path);
    final example = existing == null ? _schemaExample(schema) : null;
    if (example != null) {
      _setValueAtPath(path, example);
    }
    if (type == 'object') {
      final properties = schema['properties'];
      if (properties is Map) {
        properties.forEach((key, value) {
          if (value is Map) {
            _prefillControllers(
              value.map((k, v) => MapEntry(k.toString(), v)),
              [...path, key.toString()],
            );
          }
        });
      }
      return;
    }
    if (type == 'array') {
      final items = schema['items'];
      final list = _getValueAtPath(path);
      if (list is List) {
        for (var i = 0; i < list.length; i++) {
          if (items is Map) {
            _prefillControllers(
              items.map((k, v) => MapEntry(k.toString(), v)),
              [...path, i.toString()],
            );
          } else if (list[i] != null) {
            _controllerForPath([...path, i.toString()]).text = list[i]
                .toString();
          }
        }
      }
      return;
    }
    final current = _getValueAtPath(path);
    if (current != null) {
      _controllerForPath(path).text = current.toString();
    }
  }

  dynamic _schemaExample(Map<String, dynamic> schema) {
    if (schema.containsKey('example')) {
      return schema['example'];
    }
    final examples = schema['examples'];
    if (examples is List && examples.isNotEmpty) {
      return examples.first;
    }
    if (examples is Map) {
      for (final entry in examples.values) {
        if (entry is Map && entry.containsKey('value')) {
          return entry['value'];
        }
      }
    }
    if (schema.containsKey('default')) {
      return schema['default'];
    }
    return null;
  }

  void _normalizeOverrides(dynamic value) {
    if (value is Map<String, dynamic>) {
      value.forEach((key, child) {
        if (child is List) {
          value[key] = List<dynamic>.from(child);
        }
        _normalizeOverrides(value[key]);
      });
      return;
    }
    if (value is List) {
      for (var i = 0; i < value.length; i++) {
        final child = value[i];
        if (child is List) {
          value[i] = List<dynamic>.from(child);
        }
        _normalizeOverrides(value[i]);
      }
    }
  }

  Map<String, dynamic> _deepCopy(Map<String, dynamic> input) {
    final encoded = jsonEncode(input);
    final decoded = jsonDecode(encoded);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    return <String, dynamic>{};
  }
}
