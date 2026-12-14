import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/core/utils/helpers.dart';
import 'package:frontend/features/document_scanner/services/gemini_document_service.dart';

class DocumentAskAiScreen extends StatefulWidget {
  final String documentTitle;
  final String extractedText;
  final Map<String, dynamic> aiExtractedData;

  const DocumentAskAiScreen({
    super.key,
    required this.documentTitle,
    required this.extractedText,
    this.aiExtractedData = const {},
  });

  @override
  State<DocumentAskAiScreen> createState() => _DocumentAskAiScreenState();
}

class _DocumentAskAiScreenState extends State<DocumentAskAiScreen> {
  bool _isTranslating = false;
  String? _translatedText;
  String _targetLang = 'Hindi';

  static const _languages = ['English', 'Hindi', 'Gujarati', 'Spanish', 'French', 'German'];

  Future<void> _translate() async {
    setState(() {
      _isTranslating = true;
      _translatedText = null;
    });
    try {
      final res = await GeminiDocumentService.translateDocument(
        extractedText: widget.extractedText,
        targetLanguage: _targetLang,
      );
      if (mounted) setState(() => _translatedText = res);
    } catch (e) {
      if (mounted) {
        Helpers.showSnackBar(
          context,
          e.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isTranslating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text('Translate • ${widget.documentTitle}')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Translate Extracted Text',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _targetLang,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: _languages
                          .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                          .toList(),
                      onChanged: (v) => setState(() => _targetLang = v ?? 'Hindi'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: _isTranslating ? null : _translate,
                    child: _isTranslating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Translate'),
                  ),
                ],
              ),
              if (_translatedText != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SelectableText(
                        _translatedText!,
                        style: const TextStyle(fontSize: 14, height: 1.45),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: _translatedText!));
                            Helpers.showSnackBar(context, 'Translation copied!', isSuccess: true);
                          },
                          icon: const Icon(Icons.copy, size: 16),
                          label: const Text('Copy'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
