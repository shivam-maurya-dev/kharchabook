import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../core/bill_parser.dart';
import 'db_helper.dart';

/// On-device OCR for attach-bill: Latin pass always, Devanagari second
/// pass when the first parse is weak (Hindi bills). Sequential, never
/// concurrent (ML Kit guidance). Every step is guarded: OCR failure
/// must never crash or block manual entry.
class OcrService {
  /// ML Kit document scanner (Android): edge detection, auto-crop,
  /// straighten and shadow removal before OCR, plus gallery import so a
  /// UPI screenshot can be picked here too. Returns the scanned image
  /// path, or null when the user backed out. Throws when the scanner is
  /// unavailable (non-Android, no Play services) so the caller can fall
  /// back to the plain camera — scanning must never be a dead end.
  static Future<String?> scanDocumentImage() async {
    if (!Platform.isAndroid) {
      throw UnsupportedError('Document scanner is Android-only');
    }
    final scanner = DocumentScanner(
      options: DocumentScannerOptions(
        documentFormats: const {DocumentFormat.jpeg},
        mode: ScannerMode.full,
        pageLimit: 1,
        isGalleryImport: true,
      ),
    );
    try {
      final result = await scanner.scanDocument();
      final images = result.images;
      if (images == null || images.isEmpty) return null;
      return images.first;
    } finally {
      scanner.close();
    }
  }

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

  /// How usable is a parse? Amount + merchant + readable text length,
  /// minus a garbled-text penalty (upside-down photos OCR into junk).
  static double _quality(ParsedBill b) {
    final text = b.rawText.trim();
    if (text.isEmpty) return 0;
    final letters =
        text.replaceAll(RegExp(r'[^A-Za-z0-9\u0900-\u097F\u0A80-\u0AFF]'), '')
            .length;
    final garble = 1 - letters / text.length; // symbols/spaces ratio
    return b.overallConfidence * 100 +
        (b.amount != null ? 25 : 0) +
        (b.merchant.isNotEmpty ? 10 : 0) +
        (b.date != null ? 5 : 0) +
        (text.length > 200 ? 20 : text.length / 10) -
        garble * 30;
  }

  static Future<ParsedBill> _scanLatin(String path, String hash) async {
    final latin = await _recognize(path, TextRecognitionScript.latin);
    return BillParser.parse(latin.$1, lines: latin.$2)
        .copyWith(imageHash: hash);
  }

  /// Rotate the image and write a temp copy for re-OCR. Returns null
  /// when the image cannot be decoded (OCR failure must never crash).
  static Future<String?> _rotatedCopy(String path, int degrees) async {
    try {
      final bytes = await File(path).readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return null;
      final baked = img.bakeOrientation(decoded);
      final rotated = img.copyRotate(baked, angle: degrees);
      final dir = await getTemporaryDirectory();
      final dest = p.join(dir.path,
          'kharcha_rot${degrees}_${DateTime.now().millisecondsSinceEpoch}.jpg');
      await File(dest).writeAsBytes(img.encodeJpg(rotated, quality: 90));
      return dest;
    } catch (_) {
      return null;
    }
  }

  /// Full pipeline: OCR -> classify -> parse. Returns null only if the
  /// image could not be read at all.
  ///
  /// Rotation retry: a bill photo taken upside down / sideways OCRs into
  /// garbled text with no amount. When the first parse looks weak, the
  /// image is rotated 180, then 90, then 270 degrees and re-OCR'd,
  /// keeping whichever orientation parses best.
  static Future<ParsedBill?> scanImage(String path) async {
    try {
      final hash = await imageHash(path);
      var parsed = await _scanLatin(path, hash);
      var bestPath = path;
      if (_quality(parsed) < 85 || parsed.amount == null) {
        for (final degrees in [180, 90, 270]) {
          final rotated = await _rotatedCopy(path, degrees);
          if (rotated == null) continue;
          try {
            final candidate = await _scanLatin(rotated, hash);
            if (_quality(candidate) > _quality(parsed)) {
              parsed = candidate;
              bestPath = rotated;
            }
          } catch (_) {
            // One bad rotation must not lose the others.
          }
          if (_quality(parsed) >= 110 && parsed.amount != null) break;
        }
      }
      // Devanagari dual-pass: Hindi merchant/labels are invisible to the
      // Latin model, so retry when the Latin parse looks weak.
      if (parsed.overallConfidence < 0.75 || parsed.merchant.isEmpty) {
        try {
          final dev =
              await _recognize(bestPath, TextRecognitionScript.devanagiri);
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
  /// Amount/date candidates from BOTH passes are kept (union) so the
  /// review chips never lose an amount only one script could read.
  static ParsedBill _merge(ParsedBill a, ParsedBill b) {
    final main = a.overallConfidence >= b.overallConfidence ? a : b;
    final other = identical(main, a) ? b : a;
    final amountCandidates = <AmountCandidate>[];
    final seenAmounts = <String>{};
    for (final c in [...main.amountCandidates, ...other.amountCandidates]) {
      final key = '${c.value}|${BillParser.normalizeAmountLabel(c.label)}';
      if (seenAmounts.add(key)) amountCandidates.add(c);
    }
    amountCandidates.sort((x, y) => y.score.compareTo(x.score));
    final dateCandidates = <DateCandidate>[];
    final seenDates = <String>{};
    for (final c in [...main.dateCandidates, ...other.dateCandidates]) {
      final key =
          '${c.date.toIso8601String()}|${BillParser.normalizeAmountLabel(c.label)}';
      if (seenDates.add(key)) dateCandidates.add(c);
    }
    dateCandidates.sort((x, y) => y.score.compareTo(x.score));
    return main.copyWith(
      amount: main.amount ?? other.amount,
      amountConfidence:
          main.amount != null ? main.amountConfidence : other.amountConfidence,
      amountCandidates: amountCandidates,
      dateCandidates: dateCandidates,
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

  /// Hold a shared screenshot that arrived while the app was PIN-locked
  /// (or onboarding was not done), so it can be reviewed after unlock
  /// instead of being lost. Returns false if it was a duplicate.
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
