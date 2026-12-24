import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../core/bill_parser.dart';
import 'db_helper.dart';

/// On-device OCR for attach-bill: Latin pass always, Devanagari second
/// pass when the first parse is weak (Hindi bills). Sequential, never
/// concurrent (ML Kit guidance). Every step is guarded: OCR failure
/// must never crash or block manual entry.
class OcrService {
  static Future<String> copyToAttachments(String sourcePath) async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(dir.path, 'attachments'));
    await folder.create(recursive: true);
    final dest = p.join(folder.path,
        'bill_${DateTime.now().millisecondsSinceEpoch}${p.extension(sourcePath)}');
    await File(sourcePath).copy(dest);
    return dest;
  }

  static Future<String> imageHash(String path) async {
    try {
      final bytes = await File(path).readAsBytes();
      return sha256.convert(bytes).toString();
    } catch (_) {
      return '';
    }
  }

  static Future<(String, List<OcrLine>)> _recognize(
      String path, TextRecognitionScript script) async {
    final recognizer = TextRecognizer(script: script);
    try {
      final result =
          await recognizer.processImage(InputImage.fromFilePath(path));
      final lines = <OcrLine>[];
      for (final block in result.blocks) {
        for (final line in block.lines) {
          lines.add(OcrLine(line.text,
              height: line.boundingBox.height,
              top: line.boundingBox.top));
        }
      }
      lines.sort((a, b) => a.top.compareTo(b.top));
      return (result.text, lines);
    } finally {
      await recognizer.close();
    }
  }

  /// Full pipeline: OCR -> classify -> parse. Returns null only if the
  /// image could not be read at all.
  static Future<ParsedBill?> scanImage(String path) async {
    try {
      final hash = await imageHash(path);
      final latin = await _recognize(path, TextRecognitionScript.latin);
      var parsed = BillParser.parse(latin.$1, lines: latin.$2)
          .copyWith(imageHash: hash);
      // Devanagari dual-pass: Hindi merchant/labels are invisible to the
      // Latin model, so retry when the Latin parse looks weak.
      if (parsed.overallConfidence < 0.75 || parsed.merchant.isEmpty) {
        try {
          final dev =
              await _recognize(path, TextRecognitionScript.devanagiri);
          if (dev.$1.trim().isNotEmpty) {
            final devParsed = BillParser.parse(dev.$1, lines: dev.$2)
                .copyWith(imageHash: hash);
            parsed = _merge(parsed, devParsed);
          }
        } catch (_) {
          // Devanagari model may still be downloading via Play services;
          // Latin result stands.
        }
      }
      return parsed;
    } catch (_) {
      return null;
    }
  }

  /// Keep the stronger parse, fill its gaps from the other pass.
  static ParsedBill _merge(ParsedBill a, ParsedBill b) {
    final main = a.overallConfidence >= b.overallConfidence ? a : b;
    final other = identical(main, a) ? b : a;
    return main.copyWith(
      amount: main.amount ?? other.amount,
      amountConfidence:
          main.amount != null ? main.amountConfidence : other.amountConfidence,
      merchant: main.merchant.isNotEmpty ? main.merchant : other.merchant,
      merchantConfidence: main.merchant.isNotEmpty
          ? main.merchantConfidence
          : other.merchantConfidence,
      date: main.date ?? other.date,
      dateConfidence:
          main.date != null ? main.dateConfidence : other.dateConfidence,
      vpa: main.vpa.isNotEmpty ? main.vpa : other.vpa,
      utr: main.utr.isNotEmpty ? main.utr : other.utr,
      gstin: main.gstin.isNotEmpty ? main.gstin : other.gstin,
    );
  }

  /// Save a scanned/shared image into the drafts inbox (never lose a scan
  /// because the user backed out). Returns false if it was a duplicate.
  static Future<bool> saveScanDraft(String imagePath, ParsedBill parsed,
      {String source = 'gallery'}) async {
    final dedupe = parsed.utr.isNotEmpty
        ? 'utr:${parsed.utr}'
        : parsed.imageHash.isNotEmpty
            ? 'img:${parsed.imageHash}'
            : 'ts:${DateTime.now().millisecondsSinceEpoch}';
    final id = await DbHelper.instance.insertRow('scan_drafts', {
      'imagePath': imagePath,
      'kind': parsed.kind.name,
      'amount': parsed.amount ?? 0,
      'merchant': parsed.merchant,
      'date': (parsed.date ?? DateTime.now()).toIso8601String(),
      'source': source,
      'raw': parsed.rawText,
      'parsedJson': jsonEncode(parsed.toJson()),
      'dedupeKey': dedupe,
      'createdAt': DateTime.now().toIso8601String(),
    });
    return id > 0;
  }
}
