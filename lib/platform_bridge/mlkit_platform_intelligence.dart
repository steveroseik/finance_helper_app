import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart' as ml;
import 'package:google_mlkit_language_id/google_mlkit_language_id.dart';
import 'platform_intelligence.dart';

class MlKitPlatformIntelligence implements PlatformIntelligence {
  final ml.TextRecognizer _textRecognizer = ml.TextRecognizer(script: ml.TextRecognitionScript.latin);
  final LanguageIdentifier _languageIdentifier = LanguageIdentifier(confidenceThreshold: 0.5);

  @override
  Future<String> extractTextFromImage(String filePath) async {
    final ml.InputImage inputImage = ml.InputImage.fromFilePath(filePath);
    final ml.RecognizedText recognizedText =
        await _textRecognizer.processImage(inputImage);
    return recognizedText.text;
  }

  @override
  Future<StructuredOcrResult> extractStructuredText(String filePath) async {
    final ml.InputImage inputImage = ml.InputImage.fromFilePath(filePath);
    final ml.RecognizedText recognizedText =
        await _textRecognizer.processImage(inputImage);

    debugPrint('[MLKIT] Raw ML Kit result:');
    debugPrint('[MLKIT]   Full text length: ${recognizedText.text.length} chars');
    debugPrint('[MLKIT]   Blocks: ${recognizedText.blocks.length}');

    double maxY = 0;
    double maxX = 0;
    final blocks = <OcrBlock>[];
    var totalLines = 0;
    var totalElements = 0;
    var filteredElements = 0;

    for (final ml.TextBlock block in recognizedText.blocks) {
      final lines = <OcrLine>[];

      for (final ml.TextLine line in block.lines) {
        final elements = <OcrElement>[];

        for (final ml.TextElement element in line.elements) {
          totalElements++;
          if (element.confidence != null && element.confidence! < 0.3) {
            filteredElements++;
            continue;
          }

          elements.add(OcrElement(
            text: element.text,
            boundingBox: element.boundingBox,
            confidence: element.confidence,
            languages: List<String>.from(element.recognizedLanguages),
          ));
        }

        if (elements.isEmpty) continue;

        lines.add(OcrLine(
          text: line.text,
          boundingBox: line.boundingBox,
          confidence: line.confidence,
          elements: elements,
          languages: List<String>.from(line.recognizedLanguages),
        ));

        if (line.boundingBox.bottom > maxY) maxY = line.boundingBox.bottom;
        if (line.boundingBox.right > maxX) maxX = line.boundingBox.right;
      }

      totalLines += lines.length;

      if (lines.isNotEmpty) {
        blocks.add(OcrBlock(
          text: block.text,
          boundingBox: block.boundingBox,
          lines: lines,
          languages: List<String>.from(block.recognizedLanguages),
        ));
        debugPrint('[MLKIT]   Block [${block.boundingBox.top.toInt()},${block.boundingBox.left.toInt()}] ${block.boundingBox.width.toInt()}x${block.boundingBox.height.toInt()} — ${lines.length} lines: "${block.text.length > 80 ? '${block.text.substring(0, 80)}...' : block.text}"');
      }
    }

    debugPrint('[MLKIT]   Total: $totalLines lines, $totalElements elements ($filteredElements filtered)');
    debugPrint('[MLKIT]   Image bounds: ${maxX.toInt()}x${maxY.toInt()}');

    return StructuredOcrResult(
      fullText: recognizedText.text,
      blocks: blocks,
    );
  }

  @override
  Future<String> identifyLanguage(String text) async {
    if (text.trim().isEmpty) return 'und';
    final languageCode = await _languageIdentifier.identifyLanguage(text);
    return languageCode;
  }

  @override
  Future<PlatformCapabilities> getCapabilities() async {
    return const PlatformCapabilities(
      supportsTextRecognition: true,
      supportsLanguageIdentification: true,
    );
  }
}
