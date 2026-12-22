import 'dart:convert';

import 'package:flutter/material.dart';
import 'l10n.dart';

class RuleEditorResult {
  RuleEditorResult(this.payload);
  final Map<String, dynamic> payload;
}

class RuleEditorDialog extends StatefulWidget {
  const RuleEditorDialog({
    super.key,
    required this.routeKey,
    required this.initialRules,
  });

  final String routeKey;
  final Map<String, dynamic> initialRules;

  @override
  State<RuleEditorDialog> createState() => _RuleEditorDialogState();
}

class _RuleEditorDialogState extends State<RuleEditorDialog> {
  final delayController = TextEditingController();
  final failureController = TextEditingController();
  final statusController = TextEditingController();
  final weightsController = TextEditingController();
  final fixedBodyController = TextEditingController();
  final seedController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _prefillFromRules(widget.initialRules);
  }

  @override
  void dispose() {
    delayController.dispose();
    failureController.dispose();
    statusController.dispose();
    weightsController.dispose();
    fixedBodyController.dispose();
    seedController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.ruleEditorTitle(widget.routeKey)),
      // Fixed width so long labels aren't truncated; the top padding and the
      // spacing leave room for the outlined fields' floating labels, which
      // would otherwise be clipped by the scroll view or touch the field above.
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [
              TextField(
                controller: delayController,
                decoration: InputDecoration(labelText: l10n.ruleEditorDelay),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: failureController,
                decoration: InputDecoration(labelText: l10n.ruleEditorFailure),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              TextField(
                controller: statusController,
                decoration: InputDecoration(
                  labelText: l10n.ruleEditorForceStatus,
                ),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: weightsController,
                decoration: InputDecoration(
                  labelText: l10n.ruleEditorWeights,
                  hintText: '{"200": 0.9, "500": 0.1}',
                ),
              ),
              TextField(
                controller: fixedBodyController,
                decoration: InputDecoration(
                  labelText: l10n.ruleEditorFixedBody,
                ),
                maxLines: 4,
              ),
              TextField(
                controller: seedController,
                decoration: InputDecoration(labelText: l10n.ruleEditorSeed),
                keyboardType: TextInputType.number,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: Text(l10n.ruleEditorCancel),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(_buildPayload()),
          child: Text(l10n.ruleEditorSave),
        ),
      ],
    );
  }

  Map<String, dynamic> _buildPayload() {
    final payload = <String, dynamic>{};
    if (delayController.text.trim().isNotEmpty) {
      payload['fixedDelayMs'] = int.tryParse(delayController.text.trim());
    }
    if (failureController.text.trim().isNotEmpty) {
      payload['failureRate'] = double.tryParse(failureController.text.trim());
    }
    if (statusController.text.trim().isNotEmpty) {
      payload['forceStatus'] = int.tryParse(statusController.text.trim());
    }
    if (weightsController.text.trim().isNotEmpty) {
      try {
        payload['statusWeights'] = jsonDecode(weightsController.text.trim());
      } catch (_) {}
    }
    if (fixedBodyController.text.trim().isNotEmpty) {
      try {
        payload['fixedBody'] = jsonDecode(fixedBodyController.text.trim());
      } catch (_) {
        payload['fixedBody'] = fixedBodyController.text.trim();
      }
    }
    if (seedController.text.trim().isNotEmpty) {
      payload['seedOverride'] = int.tryParse(seedController.text.trim());
    }
    return payload;
  }

  void _prefillFromRules(Map<String, dynamic> rules) {
    final delay = rules['fixedDelayMs'];
    if (delay != null) {
      delayController.text = delay.toString();
    }
    final failure = rules['failureRate'];
    if (failure != null) {
      failureController.text = failure.toString();
    }
    final status = rules['forceStatus'];
    if (status != null) {
      statusController.text = status.toString();
    }
    final weights = rules['statusWeights'];
    if (weights != null) {
      weightsController.text = _prettyJson(weights);
    }
    final fixedBody = rules['fixedBody'];
    if (fixedBody != null) {
      fixedBodyController.text = _prettyJson(fixedBody);
    }
    final seed = rules['seedOverride'];
    if (seed != null) {
      seedController.text = seed.toString();
    }
  }

  String _prettyJson(dynamic value) {
    if (value is String) {
      return value;
    }
    try {
      return const JsonEncoder.withIndent('  ').convert(value);
    } catch (_) {
      return value.toString();
    }
  }
}
