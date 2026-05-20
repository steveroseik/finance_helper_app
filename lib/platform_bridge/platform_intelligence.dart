import 'dart:ui';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'mlkit_platform_intelligence.dart';

final platformIntelligenceProvider = Provider<PlatformIntelligence>((ref) {
  return MlKitPlatformIntelligence();
});

class OcrElement {
  final String text;
  final Rect boundingBox;
  final double? confidence;
  final List<String> languages;

  const OcrElement({
    required this.text,
    required this.boundingBox,
    this.confidence,
    this.languages = const [],
  });

  double get centerY => boundingBox.top + boundingBox.height / 2;
  double get centerX => boundingBox.left + boundingBox.width / 2;
  double get area => boundingBox.width * boundingBox.height;
}

class OcrLine {
  final String text;
  final Rect boundingBox;
  final double? confidence;
  final List<OcrElement> elements;
  final List<String> languages;

  const OcrLine({
    required this.text,
    required this.boundingBox,
    this.confidence,
    this.elements = const [],
    this.languages = const [],
  });

  double get centerY => boundingBox.top + boundingBox.height / 2;
  double get centerX => boundingBox.left + boundingBox.width / 2;
}

class OcrBlock {
  final String text;
  final Rect boundingBox;
  final List<OcrLine> lines;
  final List<String> languages;

  const OcrBlock({
    required this.text,
    required this.boundingBox,
    this.lines = const [],
    this.languages = const [],
  });

  double get centerY => boundingBox.top + boundingBox.height / 2;
  double get centerX => boundingBox.left + boundingBox.width / 2;
}

class StructuredOcrResult {
  final String fullText;
  final List<OcrBlock> blocks;

  const StructuredOcrResult({
    required this.fullText,
    required this.blocks,
  });

  List<OcrLine> get allLines =>
      blocks.expand((b) => b.lines).toList();
}

abstract class PlatformIntelligence {
  Future<String> extractTextFromImage(String filePath);
  Future<StructuredOcrResult> extractStructuredText(String filePath);
  Future<String> identifyLanguage(String text);
  Future<PlatformCapabilities> getCapabilities();
}

class PlatformCapabilities {
  final bool supportsAppIntents;
  final bool supportsOnDeviceReasoning;
  final bool supportsTextRecognition;
  final bool supportsLanguageIdentification;

  const PlatformCapabilities({
    this.supportsAppIntents = false,
    this.supportsOnDeviceReasoning = false,
    this.supportsTextRecognition = true,
    this.supportsLanguageIdentification = true,
  });
}
