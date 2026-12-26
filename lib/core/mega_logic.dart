import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:xml/xml.dart';

import '../domain/transaction.dart';
import 'feature_logic.dart';

/// Pure logic for KharchaBook v2.13 "mega" features. No Flutter deps.
///
/// Areas: encrypted backup, bank-statement import (CSV / pasted SMS /
/// PDF / XLSX), cash-flow forecast, recurring & subscription detection,
/// merchant cleanup + auto-category, duplicates / refunds / transfers,
/// search, envelopes & 50/30/20 & sinking funds, splits, GST, Indian
/// financial year, debt payoff, insights, travel, household merge,
/// lakh/crore formatting and UPI QR payloads.

double _r2(double v) => (v * 100).round() / 100;

// ---------------------------------------------------------------------------
// 1. Encrypted backup: PBKDF2-HMAC-SHA256 + ChaCha20 + HMAC (encrypt-then-MAC)
// ---------------------------------------------------------------------------

/// Password-encrypted backup envelope (JSON). Real authenticated
/// encryption in pure Dart: PBKDF2-HMAC-SHA256 derives separate
/// encryption and MAC keys, ChaCha20 (RFC 8439) encrypts, and
/// HMAC-SHA256 over header+salt+nonce+ciphertext authenticates
/// (encrypt-then-MAC). Random 16-byte salt and 12-byte nonce per backup.
class EncryptedBackup {
  static const _app = 'KharchaBookEncrypted';
  static const _version = 8;
  static const _iterations = 100000;

  static String encrypt(String plain, String password) {
    if (password.isEmpty) {
      throw const FormatException('Password must not be empty');
    }
    final rng = Random.secure();
    final salt = List<int>.generate(16, (_) => rng.nextInt(256));
    final nonce = List<int>.generate(12, (_) => rng.nextInt(256));
    final keys = _derive(password, salt, _iterations);
    final cipher = _chacha20(keys.sublist(0, 32), nonce, utf8.encode(plain));
    final mac = _mac(keys.sublist(32), _iterations, salt, nonce, cipher);
    return jsonEncode({
      'app': _app,
      'version': _version,
      'kdf': 'PBKDF2-HMAC-SHA256',
      'iterations': _iterations,
      'cipher': 'ChaCha20+HMAC-SHA256',
      'salt': base64Encode(salt),
      'nonce': base64Encode(nonce),
      'ciphertext': base64Encode(cipher),
      'mac': base64Encode(mac),
    });
  }

  /// Throws [FormatException] on wrong password, tampering or bad input.
  static String decrypt(String content, String password) {
    final Map<String, dynamic> env;
    try {
      final decoded = jsonDecode(content.trim());
      if (decoded is! Map<String, dynamic> || decoded['app'] != _app) {
        throw const FormatException('Not a KharchaBook encrypted backup');
      }
      env = decoded;
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Not a KharchaBook encrypted backup');
    }
    try {
      final iterations = (env['iterations'] as num).toInt();
      final salt = base64Decode(env['salt'] as String);
      final nonce = base64Decode(env['nonce'] as String);
      final cipher = base64Decode(env['ciphertext'] as String);
      final mac = base64Decode(env['mac'] as String);
      if (iterations < 1 || iterations > 5000000 || nonce.length != 12) {
        throw const FormatException('Corrupt encrypted backup');
      }
      final keys = _derive(password, salt, iterations);
      final expected = _mac(keys.sublist(32), iterations, salt, nonce, cipher);
      if (!_constantTimeEquals(expected, mac)) {
        throw const FormatException(
          'Wrong password or corrupted encrypted backup',
        );
      }
      return utf8.decode(_chacha20(keys.sublist(0, 32), nonce, cipher));
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Corrupt encrypted backup');
    }
  }

  static bool isEncrypted(String content) {
    try {
      final decoded = jsonDecode(content.trim());
      return decoded is Map && decoded['app'] == _app;
    } catch (_) {
      return false;
    }
  }

  static List<int> _mac(
    List<int> macKey,
    int iterations,
    List<int> salt,
    List<int> nonce,
    List<int> cipher,
  ) {
    final header = utf8.encode('$_app|$_version|$iterations|');
    return Hmac(
      sha256,
      macKey,
    ).convert([...header, ...salt, ...nonce, ...cipher]).bytes;
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  /// PBKDF2-HMAC-SHA256, 64-byte output (32 enc key + 32 MAC key).
  static List<int> _derive(String password, List<int> salt, int iterations) {
    final hmac = Hmac(sha256, utf8.encode(password));
    final out = <int>[];
    for (var block = 1; out.length < 64; block++) {
      var u = hmac.convert([
        ...salt,
        (block >> 24) & 0xff,
        (block >> 16) & 0xff,
        (block >> 8) & 0xff,
        block & 0xff,
      ]).bytes;
      final t = List<int>.of(u);
      for (var i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < t.length; j++) {
          t[j] ^= u[j];
        }
      }
      out.addAll(t);
    }
    return out.sublist(0, 64);
  }

  /// ChaCha20 stream cipher (RFC 8439), 32-byte key, 12-byte nonce.
  static List<int> _chacha20(List<int> key, List<int> nonce, List<int> data) {
    int load32(List<int> b, int o) =>
        b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24);
    final constants = utf8.encode('expand 32-byte k');
    final out = List<int>.filled(data.length, 0);
    var counter = 0;
    for (var offset = 0; offset < data.length; offset += 64) {
      final state = List<int>.filled(16, 0);
      for (var i = 0; i < 4; i++) {
        state[i] = load32(constants, i * 4);
        state[4 + i] = load32(key, i * 4);
        state[8 + i] = load32(key, 16 + i * 4);
      }
      for (var i = 0; i < 3; i++) {
        state[13 + i] = load32(nonce, i * 4);
      }
      state[12] = counter++;
      final work = List<int>.of(state);
      int rotl(int v, int n) => ((v << n) | (v >> (32 - n))) & 0xffffffff;
      void quarter(int a, int b, int c, int d) {
        work[a] = (work[a] + work[b]) & 0xffffffff;
        work[d] = rotl(work[d] ^ work[a], 16);
        work[c] = (work[c] + work[d]) & 0xffffffff;
        work[b] = rotl(work[b] ^ work[c], 12);
        work[a] = (work[a] + work[b]) & 0xffffffff;
        work[d] = rotl(work[d] ^ work[a], 8);
        work[c] = (work[c] + work[d]) & 0xffffffff;
        work[b] = rotl(work[b] ^ work[c], 7);
      }

      for (var round = 0; round < 10; round++) {
        quarter(0, 4, 8, 12);
        quarter(1, 5, 9, 13);
        quarter(2, 6, 10, 14);
        quarter(3, 7, 11, 15);
        quarter(0, 5, 10, 15);
        quarter(1, 6, 11, 12);
        quarter(2, 7, 8, 13);
        quarter(3, 4, 9, 14);
      }
      for (var i = 0; i < 64 && offset + i < data.length; i++) {
        final word = (work[i ~/ 4] + state[i ~/ 4]) & 0xffffffff;
        out[offset + i] = data[offset + i] ^ ((word >> (8 * (i % 4))) & 0xff);
      }
    }
    return out;
  }
}

// ---------------------------------------------------------------------------
// 2. Bank statement import
// ---------------------------------------------------------------------------

class StatementRow {
  final DateTime date;
  final String description;
  final double amount; // always positive
  final bool isDebit;
  final String ref;

  const StatementRow({
    required this.date,
    required this.description,
    required this.amount,
    required this.isDebit,
    this.ref = '',
  });

  /// Stable duplicate key: bank reference when present, else
  /// day + amount + direction + cleaned description.
  String get dedupeKey {
    final r = ref.trim().toLowerCase();
    if (r.isNotEmpty) return 'ref:$r';
    final d = '${date.year}-${date.month}-${date.day}';
    final desc = MegaLogic.cleanMerchant(description).toLowerCase();
    return '$d|${amount.toStringAsFixed(2)}|${isDebit ? 'dr' : 'cr'}|$desc';
  }

  @override
  String toString() =>
      'StatementRow($date, $description, $amount, ${isDebit ? 'Dr' : 'Cr'}, $ref)';
}

class StatementParser {
  // ---- public entry points -------------------------------------------------

  static List<StatementRow> parseCsvText(String text) {
    final grid = _parseDelimited(text);
    final rows = _gridToRows(grid);
    if (rows.isNotEmpty) return rows;
    return parseText(text);
  }

  /// Bank-statement lines and/or pasted SMS/UPI text (one or many).
  static List<StatementRow> parseText(String text) {
    final out = <StatementRow>[];
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    for (final line in lines) {
      final row = _parseStatementLine(line) ?? _parseSmsLine(line);
      if (row != null) out.add(row);
    }
    if (out.isEmpty && lines.length > 1) {
      // One SMS wrapped over several lines.
      final row = _parseSmsLine(lines.join(' '));
      if (row != null) out.add(row);
    }
    return out;
  }

  /// Extract text from FlateDecode streams (zlib, Tj / TJ strings), then parse.
  /// Works for the text-based PDFs Indian banks issue; scanned-image
  /// PDFs have no text layer and yield no rows.
  static List<StatementRow> parsePdfBytes(List<int> bytes) {
    final text = _extractPdfText(bytes);
    if (text.trim().isEmpty) return const [];
    return parseText(text);
  }

  static List<StatementRow> parseXlsxBytes(List<int> bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    String? sharedXml;
    String? sheetXml;
    for (final file in archive.files) {
      final name = file.name.toLowerCase();
      if (!file.isFile) continue;
      if (name.endsWith('sharedstrings.xml')) {
        sharedXml = utf8.decode(
          file.content as List<int>,
          allowMalformed: true,
        );
      } else if (name.contains('worksheets/') && name.endsWith('.xml')) {
        // Prefer sheet1; otherwise keep the first worksheet seen.
        if (sheetXml == null || name.endsWith('sheet1.xml')) {
          sheetXml = utf8.decode(
            file.content as List<int>,
            allowMalformed: true,
          );
        }
      }
    }
    if (sheetXml == null) return const [];

    final shared = <String>[];
    if (sharedXml != null) {
      for (final si in XmlDocument.parse(sharedXml).findAllElements('si')) {
        shared.add(si.findAllElements('t').map((t) => t.innerText).join());
      }
    }

    final grid = <List<String>>[];
    for (final rowEl in XmlDocument.parse(sheetXml).findAllElements('row')) {
      final cells = <int, String>{};
      var maxCol = -1;
      for (final c in rowEl.findElements('c')) {
        final col = _columnIndex(c.getAttribute('r') ?? '');
        if (col < 0) continue;
        final type = c.getAttribute('t') ?? 'n';
        final vEls = c.findElements('v');
        final v = vEls.isEmpty ? '' : vEls.first.innerText;
        String value;
        if (type == 's') {
          final idx = int.tryParse(v) ?? -1;
          value = (idx >= 0 && idx < shared.length) ? shared[idx] : '';
        } else if (type == 'inlineStr') {
          value = c.findAllElements('t').map((t) => t.innerText).join();
        } else {
          value = v;
        }
        cells[col] = value.trim();
        if (col > maxCol) maxCol = col;
      }
      if (maxCol >= 0) {
        grid.add(List.generate(maxCol + 1, (i) => cells[i] ?? ''));
      }
    }
    final rows = _gridToRows(grid);
    if (rows.isNotEmpty) return rows;
    return parseText(grid.map((r) => r.join(' ')).join('\n'));
  }

  /// Dispatch by extension, with content sniffing as a fallback
  /// (banks love mislabelled files: ".xls" that is really CSV, etc.).
  static List<StatementRow> parseBytes(List<int> bytes, String filename) {
    final lower = filename.toLowerCase();
    final isPdf =
        bytes.length > 4 &&
        bytes[0] == 0x25 && // %
        bytes[1] == 0x50 && // P
        bytes[2] == 0x44 && // D
        bytes[3] == 0x46; // F
    final isZip = bytes.length > 2 && bytes[0] == 0x50 && bytes[1] == 0x4b;
    if (isPdf || lower.endsWith('.pdf')) return parsePdfBytes(bytes);
    if (isZip || lower.endsWith('.xlsx')) {
      try {
        return parseXlsxBytes(bytes);
      } catch (_) {
        return const [];
      }
    }
    final text = utf8.decode(bytes, allowMalformed: true);
    if (lower.endsWith('.csv') || lower.endsWith('.tsv')) {
      return parseCsvText(text);
    }
    final rows = parseText(text);
    return rows.isNotEmpty ? rows : parseCsvText(text);
  }

  // ---- CSV / XLSX grid handling -------------------------------------------

  static List<List<String>> _parseDelimited(String text) {
    final firstLine = text
        .split(RegExp(r'\r?\n'))
        .firstWhere((l) => l.trim().isNotEmpty, orElse: () => '');
    var delimiter = ',';
    var best = -1;
    for (final d in [',', ';', '\t', '|']) {
      final n = d.allMatches(firstLine).length;
      if (n > best) {
        best = n;
        delimiter = d;
      }
    }
    final rows = <List<String>>[];
    var row = <String>[];
    final cell = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            cell.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          cell.write(ch);
        }
      } else if (ch == '"') {
        inQuotes = true;
      } else if (ch == delimiter) {
        row.add(cell.toString().trim());
        cell.clear();
      } else if (ch == '\n' || ch == '\r') {
        if (ch == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
        row.add(cell.toString().trim());
        cell.clear();
        if (row.any((c) => c.isNotEmpty)) rows.add(row);
        row = <String>[];
      } else {
        cell.write(ch);
      }
    }
    row.add(cell.toString().trim());
    if (row.any((c) => c.isNotEmpty)) rows.add(row);
    return rows;
  }

  static int _columnIndex(String ref) {
    var col = 0;
    var seen = false;
    for (final unit in ref.codeUnits) {
      if (unit >= 65 && unit <= 90) {
        col = col * 26 + (unit - 64);
        seen = true;
      } else if (unit >= 97 && unit <= 122) {
        col = col * 26 + (unit - 96);
        seen = true;
      } else {
        break;
      }
    }
    return seen ? col - 1 : -1;
  }

  /// Shared CSV/XLSX conversion: find the header row, map columns by
  /// keyword, then read data rows. Falls back to positional guessing.
  static List<StatementRow> _gridToRows(List<List<String>> grid) {
    if (grid.isEmpty) return const [];
    var headerAt = -1;
    Map<String, int> cols = {};
    for (var i = 0; i < grid.length && i < 15; i++) {
      final mapped = _mapHeader(grid[i]);
      if (mapped.containsKey('date') &&
          (mapped.containsKey('desc') ||
              mapped.containsKey('debit') ||
              mapped.containsKey('credit') ||
              mapped.containsKey('amount'))) {
        headerAt = i;
        cols = mapped;
        break;
      }
    }
    if (headerAt < 0) return _positionalRows(grid);

    String cell(List<String> row, String key) {
      final idx = cols[key];
      return (idx != null && idx < row.length) ? row[idx].trim() : '';
    }

    final out = <StatementRow>[];
    for (var i = headerAt + 1; i < grid.length; i++) {
      final row = grid[i];
      final date = _parseDateCell(cell(row, 'date'));
      if (date == null) continue;
      var desc = cell(row, 'desc');
      if (_isSummaryLine(desc)) continue;
      final debit = _parseAmount(cell(row, 'debit'));
      final credit = _parseAmount(cell(row, 'credit'));
      final amountCell = cell(row, 'amount');
      final amount = _parseAmount(amountCell);
      final typeCell = cell(row, 'type').toLowerCase();
      double value;
      bool isDebit;
      if (debit != null && debit.abs() > 0) {
        value = debit.abs();
        isDebit = true;
      } else if (credit != null && credit.abs() > 0) {
        value = credit.abs();
        isDebit = false;
      } else if (amount != null && amount != 0) {
        value = amount.abs();
        if (typeCell.contains('cr') || typeCell.contains('credit')) {
          isDebit = false;
        } else if (typeCell.contains('dr') || typeCell.contains('debit')) {
          isDebit = true;
        } else {
          isDebit = amount < 0 || _hasDebitMarker(amountCell)
              ? true
              : !_hasCreditMarker(amountCell) &&
                    !_creditWords.hasMatch(desc.toLowerCase());
        }
      } else {
        continue;
      }
      if (desc.isEmpty) desc = isDebit ? 'Debit' : 'Credit';
      var ref = cell(row, 'ref');
      if (ref.isEmpty) ref = _extractRef(desc);
      out.add(
        StatementRow(
          date: date,
          description: desc,
          amount: _r2(value),
          isDebit: isDebit,
          ref: ref,
        ),
      );
    }
    return out;
  }

  static Map<String, int> _mapHeader(List<String> row) {
    final cols = <String, int>{};
    void put(String key, int idx, {bool overwrite = false}) {
      if (overwrite || !cols.containsKey(key)) cols[key] = idx;
    }

    for (var i = 0; i < row.length; i++) {
      final h = row[i]
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z/ ]'), ' ')
          .trim();
      if (h.isEmpty) continue;
      if (h.contains('balance') || h.contains('bal ')) continue;
      if (h.contains('date')) {
        // Prefer transaction date over value date.
        if (!h.contains('value')) put('date', i, overwrite: true);
        put('date', i);
      } else if (h.contains('narration') ||
          h.contains('description') ||
          h.contains('particular') ||
          h.contains('details') ||
          h.contains('remark') ||
          h == 'transaction') {
        put('desc', i);
      } else if (h.contains('withdrawal') ||
          h.contains('debit') ||
          h == 'dr' ||
          h.contains('paid out')) {
        // "Debit/Credit" indicator column is a type, not an amount.
        if (h.contains('credit')) {
          put('type', i);
        } else {
          put('debit', i);
        }
      } else if (h.contains('deposit') ||
          h.contains('credit') ||
          h == 'cr' ||
          h.contains('paid in')) {
        put('credit', i);
      } else if (h.contains('amount') || h == 'amt') {
        put('amount', i);
      } else if (h.contains('ref') ||
          h.contains('utr') ||
          h.contains('cheque') ||
          h.contains('chq') ||
          h.contains('transaction id')) {
        put('ref', i);
      } else if (h == 'type' || h.contains('dr/cr') || h.contains('cr/dr')) {
        put('type', i);
      }
    }
    return cols;
  }

  /// No header: date in some cell, description = longest text cell,
  /// amounts = numeric cells (last one is usually the balance).
  static List<StatementRow> _positionalRows(List<List<String>> grid) {
    final out = <StatementRow>[];
    for (final row in grid) {
      DateTime? date;
      var dateIdx = -1;
      for (var i = 0; i < row.length; i++) {
        date = _parseDateCell(row[i]);
        if (date != null) {
          dateIdx = i;
          break;
        }
      }
      if (date == null) continue;
      final amounts = <(int, double, String)>[];
      var desc = '';
      for (var i = 0; i < row.length; i++) {
        if (i == dateIdx) continue;
        final v = _parseAmount(row[i]);
        if (v != null &&
            RegExp(r'\d').hasMatch(row[i]) &&
            row[i].replaceAll(RegExp(r'[0-9,.()\s₹-]'), '').length <= 3) {
          amounts.add((i, v, row[i]));
        } else if (row[i].length > desc.length) {
          desc = row[i];
        }
      }
      if (amounts.isEmpty || _isSummaryLine(desc)) continue;
      // With 2+ amounts the last is the running balance.
      final chosen = amounts.length >= 2 ? amounts.first : amounts.single;
      final isDebit =
          chosen.$2 < 0 ||
          _hasDebitMarker(chosen.$3) ||
          (!_hasCreditMarker(chosen.$3) &&
              !_creditWords.hasMatch(desc.toLowerCase()));
      out.add(
        StatementRow(
          date: date,
          description: desc.isEmpty ? 'Transaction' : desc,
          amount: _r2(chosen.$2.abs()),
          isDebit: isDebit,
          ref: _extractRef(desc),
        ),
      );
    }
    return out;
  }

  // ---- plain-text lines ----------------------------------------------------

  static final _creditWords = RegExp(
    r'\b(credited|credit|received|deposited|deposit|refund|salary|cashback|interest)\b',
  );
  static final _debitWords = RegExp(
    r'\b(debited|debit|paid|withdrawal|withdrawn|purchase|spent|sent|deducted)\b',
  );

  static bool _isSummaryLine(String desc) {
    final d = desc.toLowerCase();
    return d.contains('opening balance') ||
        d.contains('closing balance') ||
        d.contains('balance b/f') ||
        d.contains('balance c/f') ||
        d.trim() == 'total';
  }

  static bool _hasDebitMarker(String s) =>
      RegExp(r'\bdr\.?\b', caseSensitive: false).hasMatch(s) ||
      s.trim().startsWith('(');
  static bool _hasCreditMarker(String s) =>
      RegExp(r'\bcr\.?\b', caseSensitive: false).hasMatch(s);

  static String _extractRef(String text) {
    final labelled = RegExp(
      r'(?:ref(?:erence)?(?:\s*(?:no|number|id))?|utr|txn\s*id)[:\s#]*([A-Za-z0-9]{6,})',
      caseSensitive: false,
    ).firstMatch(text);
    if (labelled != null) return labelled.group(1)!;
    final utr = RegExp(r'\b\d{12}\b').firstMatch(text);
    return utr?.group(0) ?? '';
  }

  static StatementRow? _parseStatementLine(String line) {
    final dateMatch = _datePattern.firstMatch(line);
    if (dateMatch == null || dateMatch.start > 4) return null;
    final date = _parseDate(dateMatch.group(0)!);
    if (date == null) return null;
    final rest = line.substring(dateMatch.end).trim();
    if (_isSummaryLine(rest)) return null;

    // Amount tokens: 1,234.56 / (500.00) / 500.00 Dr / ₹500
    final amountPattern = RegExp(
      r'(?<![\d.,])\(?\s*(?:₹|rs\.?|inr)?\s*-?(?:\d{1,3}(?:,\d{2,3})+|\d+)(?:\.\d{1,2})?\s*\)?\s*(?:dr|cr)?\.?(?=\s|$)',
      caseSensitive: false,
    );
    final tokens = <(int, int, double, String)>[]; // start,end,value,raw
    for (final m in amountPattern.allMatches(rest)) {
      final raw = m.group(0)!.trim();
      if (!RegExp(r'\d').hasMatch(raw)) continue;
      final value = _parseAmount(raw);
      if (value == null || value == 0) continue;
      // Skip bare small integers that are part of a reference/description
      // unless they carry decimals, commas, currency or Dr/Cr.
      final looksMoney =
          raw.contains('.') ||
          raw.contains(',') ||
          raw.contains('₹') ||
          RegExp(r'rs|inr|dr|cr|\(|-', caseSensitive: false).hasMatch(raw) ||
          value.abs() >= 10000;
      if (!looksMoney && m.start < rest.length - raw.length - 2) continue;
      tokens.add((m.start, m.end, value, raw));
    }
    if (tokens.isEmpty) return null;

    // Last token is usually the running balance when 2+ are present.
    final chosen = tokens.length >= 2
        ? tokens[tokens.length - 2]
        : tokens.single;
    final lower = rest.toLowerCase();
    final bool isDebit;
    if (_hasDebitMarker(chosen.$4)) {
      isDebit = true;
    } else if (_hasCreditMarker(chosen.$4)) {
      isDebit = false;
    } else if (_creditWords.hasMatch(lower) && !_debitWords.hasMatch(lower)) {
      isDebit = false;
    } else {
      isDebit = true; // statement lines default to debit
    }

    var desc = rest;
    // Remove amount tokens (from the end so offsets stay valid) and
    // trailing balance markers.
    for (final t in tokens.reversed) {
      desc = desc.replaceRange(t.$1, t.$2, ' ');
    }
    desc = desc
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^[\s\-–|:,]+|[\s\-–|:,]+$'), '')
        .trim();
    if (desc.isEmpty) desc = isDebit ? 'Debit' : 'Credit';
    return StatementRow(
      date: date,
      description: desc,
      amount: _r2(chosen.$3.abs()),
      isDebit: isDebit,
      ref: _extractRef(line),
    );
  }

  static StatementRow? _parseSmsLine(String line) {
    final parsed = FeatureLogic.parsePaymentText(line);
    if (parsed == null || parsed.amount <= 0) return null;
    final now = DateTime.now();
    final date = parsed.date ?? DateTime(now.year, now.month, now.day);
    final desc = parsed.payee.trim().isNotEmpty
        ? parsed.payee.trim()
        : MegaLogic.cleanMerchant(line);
    return StatementRow(
      date: date,
      description: desc.isEmpty ? 'Transaction' : desc,
      amount: _r2(parsed.amount),
      isDebit: parsed.isDebit,
      ref: parsed.ref.isNotEmpty ? parsed.ref : _extractRef(line),
    );
  }

  // ---- date / amount primitives -------------------------------------------

  static final _datePattern = RegExp(
    r'\b(?:\d{4}-\d{1,2}-\d{1,2}|\d{1,2}[/.\-]\d{1,2}[/.\-]\d{2,4}|\d{1,2}[\s\-](?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*[\s\-]\d{2,4}|(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\s+\d{1,2},?\s+\d{4})\b',
    caseSensitive: false,
  );

  static const _months = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };

  static DateTime? _validDate(int y, int m, int d) {
    if (m < 1 || m > 12 || d < 1 || d > 31 || y < 1990 || y > 2100) {
      return null;
    }
    final date = DateTime(y, m, d);
    // Reject rollovers like 31/02.
    if (date.year != y || date.month != m || date.day != d) return null;
    return date;
  }

  /// Indian dates: dd/mm/yyyy, dd-mm-yy, dd-MMM-yyyy, yyyy-mm-dd, ...
  static DateTime? _parseDate(String raw) {
    final s = raw.trim();
    var m = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(s);
    if (m != null) {
      return _validDate(
        int.parse(m.group(1)!),
        int.parse(m.group(2)!),
        int.parse(m.group(3)!),
      );
    }
    m = RegExp(r'^(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{2,4})$').firstMatch(s);
    if (m != null) {
      var year = int.parse(m.group(3)!);
      if (year < 100) year += 2000;
      return _validDate(year, int.parse(m.group(2)!), int.parse(m.group(1)!));
    }
    m = RegExp(r'^(\d{1,2})[\s\-]([A-Za-z]{3,9})[\s\-](\d{2,4})$')
        .firstMatch(s);
    if (m != null) {
      final month = _months[m.group(2)!.toLowerCase().substring(0, 3)];
      var year = int.parse(m.group(3)!);
      if (year < 100) year += 2000;
      if (month != null) {
        return _validDate(year, month, int.parse(m.group(1)!));
      }
      return null;
    }
    m = RegExp(r'^([A-Za-z]{3,9})\s+(\d{1,2}),?\s+(\d{4})$').firstMatch(s);
    if (m != null) {
      final month = _months[m.group(1)!.toLowerCase().substring(0, 3)];
      if (month != null) {
        return _validDate(
          int.parse(m.group(3)!),
          month,
          int.parse(m.group(2)!),
        );
      }
    }
    // Datetime cells: take the date part before the space/T.
    final head = s.split(RegExp(r'[T ]')).first;
    if (head != s) return _parseDate(head);
    return null;
  }

  /// Date cell that may also be an Excel serial number.
  static DateTime? _parseDateCell(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    final parsed = _parseDate(s);
    if (parsed != null) return parsed;
    final serial = double.tryParse(s);
    if (serial != null && serial > 20000 && serial < 90000) {
      // Excel epoch 1899-12-30 (absorbs the fake 1900 leap day).
      return DateTime(1899, 12, 30).add(Duration(days: serial.floor()));
    }
    return null;
  }

  /// "1,234.56", "(500.00)" -> -500, "500 Dr" -> -500, "500 Cr" -> 500,
  /// "₹1,000", "-250". Returns null for empty / "-" / non-numeric.
  static double? _parseAmount(String raw) {
    var s = raw.trim();
    if (s.isEmpty || s == '-' || s == '--') return null;
    var negative = false;
    if (s.startsWith('(') && s.contains(')')) negative = true;
    if (RegExp(r'\bdr\.?\s*$', caseSensitive: false).hasMatch(s)) {
      negative = true;
    }
    s = s
        .replaceAll(RegExp(r'₹|rs\.?|inr', caseSensitive: false), '')
        .replaceAll(RegExp(r'\b(?:dr|cr)\.?\b', caseSensitive: false), '')
        .replaceAll(',', '')
        .replaceAll('(', '')
        .replaceAll(')', '')
        .trim();
    final value = double.tryParse(s);
    if (value == null) return null;
    return negative ? -value.abs() : value;
  }

  // ---- PDF text extraction --------------------------------------------------

  static String _extractPdfText(List<int> bytes) {
    final raw = latin1.decode(bytes);
    final out = StringBuffer();
    var searchFrom = 0;
    while (true) {
      final streamAt = raw.indexOf('stream', searchFrom);
      if (streamAt < 0) break;
      // Skip 'endstream' hits and the dictionary keyword itself.
      if (streamAt >= 3 && raw.substring(streamAt - 3, streamAt) == 'end') {
        searchFrom = streamAt + 6;
        continue;
      }
      var start = streamAt + 6;
      if (start < raw.length && raw[start] == '\r') start++;
      if (start < raw.length && raw[start] == '\n') start++;
      final end = raw.indexOf('endstream', start);
      if (end < 0) break;
      var endTrim = end;
      while (endTrim > start &&
          (raw[endTrim - 1] == '\n' || raw[endTrim - 1] == '\r')) {
        endTrim--;
      }
      final streamBytes = bytes.sublist(start, endTrim);
      String content;
      try {
        content = latin1.decode(zlib.decode(streamBytes));
      } catch (_) {
        content = latin1.decode(streamBytes);
      }
      out.writeln(_pdfContentText(content));
      searchFrom = end + 9;
    }
    if (out.toString().trim().isEmpty) {
      // Uncompressed / minimal PDFs: pull Tj strings from the whole file.
      return _pdfContentText(raw);
    }
    return out.toString();
  }

  static String _pdfContentText(String content) {
    final out = StringBuffer();
    // Tokenise: (string) , <hex> , [ ... ] TJ , Tj/Td/T*/'/" operators.
    final token = RegExp(
      r'\((?:\\.|[^\\()])*\)|<([0-9A-Fa-f\s]+)>|\b(Tj|TJ|Td|TD|T\*)\b',
    );
    var pending = <String>[];
    for (final m in token.allMatches(content)) {
      final tok = m.group(0)!;
      if (tok.startsWith('(')) {
        pending.add(_unescapePdfString(tok.substring(1, tok.length - 1)));
      } else if (tok.startsWith('<')) {
        final hex = (m.group(1) ?? '').replaceAll(RegExp(r'\s'), '');
        final buf = StringBuffer();
        for (var i = 0; i + 1 < hex.length; i += 2) {
          buf.writeCharCode(int.parse(hex.substring(i, i + 2), radix: 16));
        }
        pending.add(buf.toString());
      } else {
        // Operator: flush pending strings as one text run.
        if (pending.isNotEmpty) {
          out.write(pending.join());
          pending = <String>[];
        }
        if (tok == 'Td' || tok == 'TD' || tok == 'T*') {
          out.write('\n');
        } else {
          out.write(' ');
        }
      }
    }
    if (pending.isNotEmpty) out.write(pending.join());
    // Collapse the space-joined runs into lines where a date starts.
    return out
        .toString()
        .replaceAll(RegExp(r' {2,}'), ' ')
        .replaceAllMapped(
          RegExp(r'\s+(?=\d{1,2}[/.\-]\d{1,2}[/.\-]\d{2,4}\b)'),
          (_) => '\n',
        );
  }

  static String _unescapePdfString(String s) {
    final out = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final ch = s[i];
      if (ch != r'\' || i + 1 >= s.length) {
        out.write(ch);
        continue;
      }
      final next = s[i + 1];
      if ('01234567'.contains(next)) {
        var octal = next;
        var j = i + 2;
        while (j < s.length && octal.length < 3 && '01234567'.contains(s[j])) {
          octal += s[j];
          j++;
        }
        out.writeCharCode(int.parse(octal, radix: 8));
        i = j - 1;
      } else {
        out.write(switch (next) {
          'n' => '\n',
          'r' => '\r',
          't' => '\t',
          _ => next,
        });
        i++;
      }
    }
    return out.toString();
  }
}

typedef ForecastPoint = ({DateTime date, double balance});

class MegaLogic {
  // ---- 3. Forecast & safe-to-spend -----------------------------------------

  /// Cash-flow forecast for the next [days] days.
  ///
  /// [dailyBurn] is the signed average daily net (income - expense)
  /// over the last 90 days, EXCLUDING recurring-template transactions
  /// so recurring items are not double-counted: their future
  /// occurrences are added explicitly, as are [knownFuture] deltas.
  /// Negative dailyBurn = net spending. Approximation: one-off large
  /// items in the last 90 days still sway the average.
  static ({
    List<ForecastPoint> points,
    double lowest,
    DateTime lowestDate,
    double endBalance,
    double dailyBurn,
  })
  forecast({
    required List<Txn> txns,
    required double currentBalance,
    required int days,
    required DateTime now,
    List<({DateTime date, double delta, String label})> knownFuture = const [],
  }) {
    final today = DateTime(now.year, now.month, now.day);
    final horizon = days < 0 ? 0 : days;
    final since = today.subtract(const Duration(days: 90));
    var net = 0.0;
    for (final t in txns) {
      if (t.isRecurring || t.type == TxnType.transfer) continue;
      if (t.date.isBefore(since) || t.date.isAfter(now)) continue;
      net += t.type == TxnType.income ? t.amount : -t.amount;
    }
    final dailyBurn = net / 90;

    // Future deltas by day offset (1..horizon).
    final deltas = <int, double>{};
    void addDelta(DateTime date, double delta) {
      final day = DateTime(date.year, date.month, date.day);
      final offset = day.difference(today).inDays;
      if (offset >= 1 && offset <= horizon) {
        deltas[offset] = (deltas[offset] ?? 0) + delta;
      }
    }

    // Recurring templates: latest occurrence per template identity.
    final templates = <String, Txn>{};
    for (final t in txns.where((t) => t.isRecurring)) {
      final key =
          '${t.category}|${t.payee}|${t.amount}|${t.recurrence}|${t.type.name}';
      final prev = templates[key];
      if (prev == null || t.date.isAfter(prev.date)) templates[key] = t;
    }
    for (final t in templates.values) {
      if (t.type == TxnType.transfer) continue;
      final signed = t.type == TxnType.income ? t.amount : -t.amount;
      var due = t.date;
      // A future-dated template counts itself; otherwise advance.
      var guard = 0;
      while (!due.isAfter(today) && guard++ < 1000) {
        final next = t.nextDueFrom(due);
        if (next == null) break;
        due = next;
      }
      guard = 0;
      while (!due.isAfter(today.add(Duration(days: horizon))) &&
          guard++ < 1000) {
        addDelta(due, signed);
        final next = t.nextDueFrom(due);
        if (next == null) break;
        due = next;
      }
    }
    for (final k in knownFuture) {
      addDelta(k.date, k.delta);
    }

    final points = <ForecastPoint>[];
    var balance = currentBalance;
    var lowest = currentBalance;
    var lowestDate = today;
    for (var i = 1; i <= horizon; i++) {
      balance += dailyBurn + (deltas[i] ?? 0);
      final date = today.add(Duration(days: i));
      points.add((date: date, balance: _r2(balance)));
      if (balance < lowest) {
        lowest = balance;
        lowestDate = date;
      }
    }
    return (
      points: points,
      lowest: _r2(lowest),
      lowestDate: lowestDate,
      endBalance: _r2(balance),
      dailyBurn: _r2(dailyBurn),
    );
  }

  /// Per-day amount safe to spend until [nextSalary], after reserving
  /// [upcomingBills]. Never negative.
  static double salarySafeToSpend({
    required double balance,
    required double upcomingBills,
    required DateTime now,
    required DateTime nextSalary,
  }) {
    final available = balance - upcomingBills;
    if (available <= 0) return 0;
    final today = DateTime(now.year, now.month, now.day);
    final salaryDay = DateTime(
      nextSalary.year,
      nextSalary.month,
      nextSalary.day,
    );
    final days = salaryDay.difference(today).inDays;
    if (days <= 0) return _r2(available);
    return _r2(available / days);
  }

  // ---- 4. Recurring & subscriptions -----------------------------------------

  /// Detect recurring payments: grouped by payee (else category) and
  /// similar amount, with weekly/monthly/yearly/daily spacing.
  /// Explicitly-marked recurring txns count even with one occurrence.
  static List<
    ({String label, double amount, String cadence, int count, DateTime nextDue})
  >
  detectRecurring(List<Txn> txns) {
    final groups = <String, List<Txn>>{};
    for (final t in txns) {
      if (t.type == TxnType.transfer) continue;
      final label = t.payee.trim().isNotEmpty
          ? cleanMerchant(t.payee)
          : t.category;
      groups
          .putIfAbsent('${t.type.name}|${label.toLowerCase()}', () => [])
          .add(t);
    }
    final out =
        <
          ({
            String label,
            double amount,
            String cadence,
            int count,
            DateTime nextDue,
          })
        >[];
    for (final group in groups.values) {
      group.sort((a, b) => a.date.compareTo(b.date));
      // Cluster by approximate amount (within 5% or ₹10).
      final clusters = <List<Txn>>[];
      for (final t in group) {
        var placed = false;
        for (final cluster in clusters) {
          final ref = cluster.first.amount;
          if ((t.amount - ref).abs() <= max(10, ref * 0.05)) {
            cluster.add(t);
            placed = true;
            break;
          }
        }
        if (!placed) clusters.add([t]);
      }
      for (final cluster in clusters) {
        final marked = cluster.where((t) => t.isRecurring).toList();
        String? cadence;
        int? intervalDays;
        if (cluster.length >= 2) {
          final gaps = <int>[
            for (var i = 1; i < cluster.length; i++)
              cluster[i].date.difference(cluster[i - 1].date).inDays,
          ]..sort();
          final median = gaps[gaps.length ~/ 2];
          if (median >= 1 && median <= 2) {
            cadence = 'daily';
            intervalDays = 1;
          } else if (median >= 5 && median <= 9) {
            cadence = 'weekly';
            intervalDays = 7;
          } else if (median >= 25 && median <= 35) {
            cadence = 'monthly';
            intervalDays = 30;
          } else if (median >= 350 && median <= 380) {
            cadence = 'yearly';
            intervalDays = 365;
          }
        }
        if (cadence == null && marked.isNotEmpty) {
          cadence = marked.last.recurrence;
          intervalDays = switch (cadence) {
            'daily' => 1,
            'weekly' => 7,
            'monthly' => 30,
            'yearly' => 365,
            _ => null,
          };
          if (intervalDays == null) cadence = null;
        }
        if (cadence == null || intervalDays == null) continue;
        final last = cluster.last;
        final nextDue = cadence == 'monthly'
            ? DateTime(
                last.date.year,
                last.date.month + 1,
                min(
                  last.date.day,
                  DateTime(last.date.year, last.date.month + 2, 0).day,
                ),
              )
            : cadence == 'yearly'
            ? DateTime(last.date.year + 1, last.date.month, last.date.day)
            : last.date.add(Duration(days: intervalDays));
        final label = last.payee.trim().isNotEmpty
            ? cleanMerchant(last.payee)
            : last.category;
        out.add((
          label: label,
          amount: _r2(
            cluster.fold(0.0, (s, t) => s + t.amount) / cluster.length,
          ),
          cadence: cadence,
          count: cluster.length,
          nextDue: nextDue,
        ));
      }
    }
    out.sort((a, b) => a.nextDue.compareTo(b.nextDue));
    return out;
  }

  /// Subscription price-rise audit over monthly charge [history].
  /// Price rises first, then by yearly cost descending.
  static List<
    ({
      String name,
      double oldAmount,
      double newAmount,
      double yearlyCost,
      bool priceRise,
    })
  >
  subscriptionAudit(
    List<({String name, double amount, DateTime date})> history,
  ) {
    final groups =
        <String, List<({String name, double amount, DateTime date})>>{};
    for (final h in history) {
      groups.putIfAbsent(h.name.trim().toLowerCase(), () => []).add(h);
    }
    final out =
        <
          ({
            String name,
            double oldAmount,
            double newAmount,
            double yearlyCost,
            bool priceRise,
          })
        >[];
    for (final group in groups.values) {
      group.sort((a, b) => a.date.compareTo(b.date));
      final oldAmount = group.first.amount;
      final newAmount = group.last.amount;
      out.add((
        name: group.last.name,
        oldAmount: _r2(oldAmount),
        newAmount: _r2(newAmount),
        yearlyCost: _r2(newAmount * 12),
        priceRise: newAmount > oldAmount * 1.001,
      ));
    }
    out.sort((a, b) {
      if (a.priceRise != b.priceRise) return a.priceRise ? -1 : 1;
      return b.yearlyCost.compareTo(a.yearlyCost);
    });
    return out;
  }

  // ---- 5. Merchant cleanup, auto-category, duplicates, refunds -------------

  /// "UPI/402312345678/SWIGGY BANGALORE" -> "Swiggy Bangalore";
  /// strips UPI/NEFT/IMPS/POS prefixes, reference numbers, VPA domains
  /// and bank codes, then title-cases.
  static String cleanMerchant(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return '';
    // VPA: name@okbank -> name
    s = s.replaceAll(RegExp(r'@[A-Za-z0-9.\-]+'), ' ');
    const noise = {
      'upi',
      'neft',
      'imps',
      'rtgs',
      'pos',
      'ach',
      'ecs',
      'nach',
      'atm',
      'ref',
      'txn',
      'transaction',
      'payment',
      'paid',
      'to',
      'from',
      'via',
      'cr',
      'dr',
      'credit',
      'debit',
      'transfer',
      'trf',
      'bill',
      'pay',
      'ind',
      'india',
      'ltd',
      'limited',
      'pvt',
      'private',
      'www',
      'com',
      'in',
      'the',
      'for',
      'a/c',
      'ac',
      'account',
      'bank',
    };
    // Split on common separators and score segments: prefer the longest
    // segment made of real words (not numbers / bank IFSC-like codes).
    final segments = s.split(RegExp(r'[/|:*\-–—]+'));
    String cleanSegment(String segment) {
      final words = segment
          .replaceAll(RegExp(r'[^A-Za-z& ]'), ' ')
          .split(RegExp(r'\s+'))
          .where(
            (w) =>
                w.length > 1 &&
                !noise.contains(w.toLowerCase()) &&
                !RegExp(r'^[A-Za-z]{4}\d').hasMatch(w),
          )
          .toList();
      return words.join(' ');
    }

    var best = '';
    for (final segment in segments) {
      final cleaned = cleanSegment(segment);
      if (cleaned.length > best.length) best = cleaned;
    }
    if (best.isEmpty) best = cleanSegment(s);
    if (best.isEmpty) {
      // Fall back to the raw text minus long numbers.
      best = s.replaceAll(RegExp(r'\d{4,}'), ' ').trim();
    }
    return best
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .map(
          (w) => w.length <= 2
              ? w.toUpperCase()
              : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}',
        )
        .join(' ');
  }

  static const _builtInCategories = <String, String>{
    'swiggy': 'Food',
    'zomato': 'Food',
    'dominos': 'Food',
    'mcdonald': 'Food',
    'kfc': 'Food',
    'blinkit': 'Groceries',
    'bigbasket': 'Groceries',
    'zepto': 'Groceries',
    'dmart': 'Groceries',
    'amazon': 'Shopping',
    'flipkart': 'Shopping',
    'myntra': 'Shopping',
    'meesho': 'Shopping',
    'uber': 'Transport',
    'ola': 'Transport',
    'rapido': 'Transport',
    'irctc': 'Travel',
    'makemytrip': 'Travel',
    'netflix': 'Entertainment',
    'hotstar': 'Entertainment',
    'spotify': 'Entertainment',
    'youtube': 'Entertainment',
    'jio': 'Bills',
    'airtel': 'Bills',
    'vi ': 'Bills',
    'electricity': 'Bills',
    'apollo': 'Health',
    'pharmeasy': 'Health',
    'netmeds': 'Health',
    'practo': 'Health',
  };

  /// Category for [payee]: user [rules] (substring, longest key wins)
  /// first, then built-in merchant knowledge. Null when unknown.
  static String? merchantCategory(String payee, Map<String, String> rules) {
    final haystack =
        '${payee.toLowerCase()} ${cleanMerchant(payee).toLowerCase()}';
    String? bestCategory;
    var bestLength = -1;
    rules.forEach((key, category) {
      final k = key.trim().toLowerCase();
      if (k.isNotEmpty && haystack.contains(k) && k.length > bestLength) {
        bestLength = k.length;
        bestCategory = category;
      }
    });
    if (bestCategory != null) return bestCategory;
    for (final entry in _builtInCategories.entries) {
      if (haystack.contains(entry.key)) return entry.value;
    }
    return null;
  }

  /// Duplicate when UTR/reference matches, or same amount + same day +
  /// same cleaned payee (category when payee is blank) + same type.
  static bool isDuplicateTxn(Txn candidate, List<Txn> existing) {
    for (final t in existing) {
      if (candidate.utr.trim().isNotEmpty &&
          t.utr.trim().isNotEmpty &&
          candidate.utr.trim().toLowerCase() == t.utr.trim().toLowerCase()) {
        return true;
      }
      if (t.type != candidate.type) continue;
      if ((t.amount - candidate.amount).abs() > 0.01) continue;
      if (t.date.year != candidate.date.year ||
          t.date.month != candidate.date.month ||
          t.date.day != candidate.date.day) {
        continue;
      }
      final a = candidate.payee.trim().isNotEmpty
          ? cleanMerchant(candidate.payee).toLowerCase()
          : candidate.category.toLowerCase();
      final b = t.payee.trim().isNotEmpty
          ? cleanMerchant(t.payee).toLowerCase()
          : t.category.toLowerCase();
      if (a.isNotEmpty && a == b) return true;
    }
    return false;
  }

  /// Income that looks like a refund of an earlier expense: similar
  /// amount within 90 days, same merchant or refund wording.
  static List<({Txn expense, Txn refund})> refundCandidates(List<Txn> txns) {
    final expenses = txns.where((t) => t.type == TxnType.expense).toList();
    final incomes = txns.where((t) => t.type == TxnType.income).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final usedExpenses = <Txn>{};
    final out = <({Txn expense, Txn refund})>[];
    for (final income in incomes) {
      final text = '${income.payee} ${income.note} ${income.category}'
          .toLowerCase();
      final saysRefund =
          text.contains('refund') ||
          text.contains('cashback') ||
          text.contains('reversal');
      Txn? best;
      for (final expense in expenses) {
        if (usedExpenses.contains(expense)) continue;
        if (expense.date.isAfter(income.date)) continue;
        if (income.date.difference(expense.date).inDays > 90) continue;
        final tolerance = max(1.0, expense.amount * 0.01);
        if ((expense.amount - income.amount).abs() > tolerance) continue;
        final sameMerchant =
            expense.payee.trim().isNotEmpty &&
            income.payee.trim().isNotEmpty &&
            cleanMerchant(expense.payee).toLowerCase() ==
                cleanMerchant(income.payee).toLowerCase();
        if (!sameMerchant && !saysRefund) continue;
        if (best == null || expense.date.isAfter(best.date)) best = expense;
      }
      if (best != null) {
        usedExpenses.add(best);
        out.add((expense: best, refund: income));
      }
    }
    return out;
  }

  /// ATM withdrawals, credit-card bill payments and self transfers —
  /// money moving, not spending.
  static bool isTransferLike(String description) {
    final d = description.toLowerCase();
    if (RegExp(r'\batm\b').hasMatch(d)) return true;
    if (d.contains('credit card') &&
        (d.contains('bill') || d.contains('payment') || d.contains('pay'))) {
      return true;
    }
    if (RegExp(r'\bcc\s*(bill|payment)\b').hasMatch(d)) return true;
    if (d.contains('self transfer') ||
        d.contains('transfer to self') ||
        d.contains('own account') ||
        d.contains('own a/c') ||
        RegExp(r'\bto self\b').hasMatch(d) ||
        RegExp(r'\bself\b.*\b(neft|imps|upi|transfer)\b').hasMatch(d)) {
      return true;
    }
    return false;
  }

  // ---- 6. Search -------------------------------------------------------------

  static List<Txn> searchTxns(
    List<Txn> txns,
    String query, {
    String? tag,
    String? category,
    TxnType? type,
    double? minAmount,
    double? maxAmount,
  }) {
    final tokens = query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    final out = txns.where((t) {
      if (type != null && t.type != type) return false;
      if (category != null &&
          t.category.toLowerCase() != category.toLowerCase()) {
        return false;
      }
      if (minAmount != null && t.amount < minAmount) return false;
      if (maxAmount != null && t.amount > maxAmount) return false;
      if (tag != null) {
        final tags = t.tags
            .split(',')
            .map((e) => e.trim().toLowerCase())
            .toSet();
        if (!tags.contains(tag.trim().toLowerCase())) return false;
      }
      if (tokens.isEmpty) return true;
      final haystack =
          '${t.payee} ${t.note} ${t.category} ${t.tags} ${t.wallet} '
                  '${t.toWallet} ${t.utr} ${t.amount.toStringAsFixed(2)}'
              .toLowerCase();
      return tokens.every(haystack.contains);
    }).toList()..sort((a, b) => b.date.compareTo(a.date));
    return out;
  }

  // ---- 7. Envelopes, 50/30/20, sinking funds, reconciliation -------------

  /// Split [total] across categories in proportion to [parts]
  /// (weights or draft amounts). Paise-exact: sums to [total].
  static Map<String, double> splitBillCategories(
    double total,
    Map<String, double> parts,
  ) => unequalSplit(total, parts);

  static ({double left, double usage, bool overspent}) envelopeStatus({
    required double assigned,
    required double spent,
    double rolloverIn = 0,
  }) {
    final available = assigned + rolloverIn;
    final left = available - spent;
    final usage = available > 0 ? spent / available : (spent > 0 ? 1.0 : 0.0);
    return (left: _r2(left), usage: usage, overspent: left < -0.005);
  }

  /// Move [amount] of cover from envelope [from] to envelope [to]
  /// (e.g. cover an overspent envelope). Returns a new map; [from]
  /// may go negative if it did not have enough left.
  static Map<String, double> moveEnvelopeCover(
    Map<String, double> left,
    String from,
    String to,
    double amount,
  ) {
    final out = Map<String, double>.of(left);
    out[from] = _r2((out[from] ?? 0) - amount);
    out[to] = _r2((out[to] ?? 0) + amount);
    return out;
  }

  static ({double needs, double wants, double savings}) fiftyThirtyTwenty(
    double income,
  ) {
    final split = unequalSplit(income, {
      'needs': 50,
      'wants': 30,
      'savings': 20,
    });
    return (
      needs: split['needs'] ?? 0,
      wants: split['wants'] ?? 0,
      savings: split['savings'] ?? 0,
    );
  }

  /// Monthly saving needed to reach [target] by [due].
  static double sinkingFundMonthly({
    required double target,
    required DateTime due,
    required DateTime now,
    double saved = 0,
  }) {
    final remaining = target - saved;
    if (remaining <= 0) return 0;
    var months = (due.year - now.year) * 12 + (due.month - now.month);
    if (due.day < now.day) months -= 1;
    if (months < 1) {
      // Due within a month (or overdue): whole remainder is needed now.
      return _r2(remaining);
    }
    return _r2(remaining / months);
  }

  static ({double difference, bool matched, String hint}) reconciliation({
    required double appBalance,
    required double realBalance,
  }) {
    final difference = _r2(appBalance - realBalance);
    if (difference.abs() < 0.01) {
      return (difference: 0, matched: true, hint: 'Balances match');
    }
    return (
      difference: difference,
      matched: false,
      hint: difference > 0
          ? 'App is higher: a spend may be missing or income counted twice'
          : 'App is lower: income may be missing or a spend counted twice',
    );
  }

  // ---- 8. Splits -------------------------------------------------------------

  /// Split [total] by [weights], paise-exact (largest remainder).
  /// Zero/negative weights get nothing; all-zero weights split equally.
  static Map<String, double> unequalSplit(
    double total,
    Map<String, double> weights,
  ) {
    if (weights.isEmpty) return {};
    var effective = {
      for (final e in weights.entries) e.key: e.value > 0 ? e.value : 0.0,
    };
    var weightSum = effective.values.fold(0.0, (s, v) => s + v);
    if (weightSum <= 0) {
      effective = {for (final k in weights.keys) k: 1.0};
      weightSum = weights.length.toDouble();
    }
    final totalPaise = (total * 100).round();
    final raw = <String, double>{
      for (final e in effective.entries)
        e.key: totalPaise * e.value / weightSum,
    };
    final paise = <String, int>{
      for (final e in raw.entries) e.key: e.value.floor(),
    };
    var remainder = totalPaise - paise.values.fold(0, (s, v) => s + v);
    final byFraction = raw.entries.toList()
      ..sort(
        (a, b) =>
            (b.value - b.value.floor()).compareTo(a.value - a.value.floor()),
      );
    var i = 0;
    while (remainder > 0 && byFraction.isNotEmpty) {
      final key = byFraction[i % byFraction.length].key;
      paise[key] = paise[key]! + 1;
      remainder--;
      i++;
    }
    return {for (final e in paise.entries) e.key: e.value / 100};
  }

  /// Each item split equally among its people; returns per-person totals.
  static Map<String, double> itemisedSplit(
    List<({String item, double amount, List<String> people})> items,
  ) {
    final out = <String, double>{};
    for (final item in items) {
      if (item.people.isEmpty) continue;
      final shares = unequalSplit(item.amount, {
        for (final p in item.people) p: 1.0,
      });
      shares.forEach((person, share) {
        out[person] = _r2((out[person] ?? 0) + share);
      });
    }
    return out;
  }

  /// Net balance per person: positive = should receive, negative = owes.
  static Map<String, double> multiPayerBalances({
    required Map<String, double> paid,
    required Map<String, double> owed,
  }) {
    final people = {...paid.keys, ...owed.keys};
    return {for (final p in people) p: _r2((paid[p] ?? 0) - (owed[p] ?? 0))};
  }

  // ---- 9. GST & Indian financial year ---------------------------------------

  /// Split a GST-inclusive amount. Intra-state: CGST+SGST halves;
  /// inter-state: IGST. Paise-exact: parts sum to [amountInclGst].
  static ({double base, double cgst, double sgst, double igst, double total})
  gstSplit({
    required double amountInclGst,
    required double ratePercent,
    required bool interState,
  }) {
    final total = _r2(amountInclGst);
    if (ratePercent <= 0) {
      return (base: total, cgst: 0, sgst: 0, igst: 0, total: total);
    }
    final base = _r2(amountInclGst / (1 + ratePercent / 100));
    final tax = _r2(total - base);
    if (interState) {
      return (base: base, cgst: 0, sgst: 0, igst: tax, total: total);
    }
    final sgst = _r2(tax / 2);
    final cgst = _r2(tax - sgst);
    return (base: base, cgst: cgst, sgst: sgst, igst: 0, total: total);
  }

  /// Indian financial year (Apr-Mar), e.g. 2026-27.
  static String financialYear(DateTime date) {
    final startYear = date.month >= 4 ? date.year : date.year - 1;
    final endShort = ((startYear + 1) % 100).toString().padLeft(2, '0');
    return '$startYear-$endShort';
  }

  /// Range for an FY label like "2026-27": [start] = 1 Apr 2026,
  /// [end] = 1 Apr 2027 (exclusive), so `!date.isBefore(start) &&
  /// date.isBefore(end)` selects the whole year.
  static ({DateTime start, DateTime end}) fyRange(String fy) {
    final match = RegExp(r'(\d{4})').firstMatch(fy);
    if (match == null) {
      throw FormatException('Bad financial year: $fy');
    }
    final startYear = int.parse(match.group(1)!);
    return (
      start: DateTime(startYear, 4, 1),
      end: DateTime(startYear + 1, 4, 1),
    );
  }

  // ---- 10. Debt payoff & card utilisation -----------------------------------

  /// Simulate monthly payoff. Total monthly budget = sum of minimums
  /// + [extraMonthly] (freed minimums roll into the target debt).
  /// Avalanche targets highest APR, snowball smallest balance.
  /// [order] is the payoff order. Capped at 600 months.
  static ({int months, double totalInterest, List<String> order}) debtPayoff(
    List<({String name, double balance, double aprPercent, double minPayment})>
    debts, {
    required double extraMonthly,
    required bool avalanche,
  }) {
    final balances = <String, double>{
      for (final d in debts)
        if (d.balance > 0) d.name: d.balance,
    };
    if (balances.isEmpty) {
      return (months: 0, totalInterest: 0, order: const <String>[]);
    }
    final apr = {for (final d in debts) d.name: d.aprPercent};
    final mins = {for (final d in debts) d.name: d.minPayment};
    final budget = debts.fold(0.0, (s, d) => s + d.minPayment) + extraMonthly;
    final order = <String>[];
    var totalInterest = 0.0;
    var months = 0;
    while (balances.isNotEmpty && months < 600) {
      months++;
      // Interest first.
      for (final name in balances.keys.toList()) {
        final interest = balances[name]! * (apr[name] ?? 0) / 1200;
        totalInterest += interest;
        balances[name] = balances[name]! + interest;
      }
      var remaining = budget;
      // Minimums on everything.
      for (final name in balances.keys.toList()) {
        if (remaining <= 0) break;
        final pay = min(remaining, min(mins[name] ?? 0, balances[name]!));
        balances[name] = balances[name]! - pay;
        remaining -= pay;
      }
      // Extra to the target debt, cascading when it clears.
      while (remaining > 0.005 && balances.values.any((b) => b > 0.005)) {
        final alive = balances.entries.where((e) => e.value > 0.005).toList();
        alive.sort(
          (a, b) => avalanche
              ? (apr[b.key] ?? 0).compareTo(apr[a.key] ?? 0)
              : a.value.compareTo(b.value),
        );
        final target = alive.first.key;
        final pay = min(remaining, balances[target]!);
        balances[target] = balances[target]! - pay;
        remaining -= pay;
      }
      final cleared = balances.entries.where((e) => e.value <= 0.005).toList();
      for (final e in cleared) {
        order.add(e.key);
        balances.remove(e.key);
      }
    }
    // Anything left after the cap is appended in target order.
    if (balances.isNotEmpty) {
      final left = balances.keys.toList()
        ..sort(
          (a, b) => avalanche
              ? (apr[b] ?? 0).compareTo(apr[a] ?? 0)
              : balances[a]!.compareTo(balances[b]!),
        );
      order.addAll(left);
    }
    return (months: months, totalInterest: _r2(totalInterest), order: order);
  }

  /// Utilisation ratio (0..1 normally, >1 when over limit).
  static double cardUtilisation(double due, double limit) {
    if (limit <= 0) return 0;
    final ratio = due / limit;
    return ratio < 0 ? 0 : ratio;
  }

  // ---- 11. Insights -----------------------------------------------------------

  /// Headline insights: category spike vs last month (same period),
  /// top merchant, no-spend streak, budget pace and FY spend total.
  static List<({String title, String detail, double value})> insights(
    List<Txn> txns,
    DateTime now,
  ) {
    final out = <({String title, String detail, double value})>[];
    final expenses = txns.where((t) => t.type == TxnType.expense).toList();
    final monthStart = DateTime(now.year, now.month, 1);
    final lastMonthStart = DateTime(now.year, now.month - 1, 1);
    final lastMonthSameDay = DateTime(
      now.year,
      now.month - 1,
      now.day,
      23,
      59,
      59,
    );

    Map<String, double> byCategory(DateTime from, DateTime to) {
      final map = <String, double>{};
      for (final t in expenses) {
        if (!t.date.isBefore(from) && !t.date.isAfter(to)) {
          map[t.category] = (map[t.category] ?? 0) + t.amount;
        }
      }
      return map;
    }

    final thisMonth = byCategory(monthStart, now);
    final lastMonth = byCategory(lastMonthStart, lastMonthSameDay);

    // Spike cause: biggest category increase vs last month same period.
    String? spikeCategory;
    var spikeIncrease = 0.0;
    thisMonth.forEach((category, amount) {
      final before = lastMonth[category] ?? 0;
      final increase = amount - before;
      final bigEnough =
          increase > 500 && (before == 0 || amount > before * 1.2);
      if (bigEnough && increase > spikeIncrease) {
        spikeIncrease = increase;
        spikeCategory = category;
      }
    });
    if (spikeCategory != null) {
      final before = lastMonth[spikeCategory] ?? 0;
      out.add((
        title: 'Spending spike: $spikeCategory',
        detail:
            '${lakhFormat(thisMonth[spikeCategory]!)} this month vs '
            '${lakhFormat(before)} by this date last month',
        value: _r2(spikeIncrease),
      ));
    }

    // Top merchant this month.
    final byMerchant = <String, double>{};
    for (final t in expenses) {
      if (t.date.isBefore(monthStart) || t.date.isAfter(now)) continue;
      final merchant = t.payee.trim().isNotEmpty
          ? cleanMerchant(t.payee)
          : t.category;
      byMerchant[merchant] = (byMerchant[merchant] ?? 0) + t.amount;
    }
    if (byMerchant.isNotEmpty) {
      final top = byMerchant.entries.reduce(
        (a, b) => a.value >= b.value ? a : b,
      );
      out.add((
        title: 'Top merchant: ${top.key}',
        detail: '${lakhFormat(top.value)} spent this month',
        value: _r2(top.value),
      ));
    }

    // No-spend streak ending today.
    final spendDays = expenses
        .map((t) => DateTime(t.date.year, t.date.month, t.date.day))
        .toSet();
    var streak = 0;
    var cursor = DateTime(now.year, now.month, now.day);
    while (!spendDays.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
      if (streak > 365) break;
    }
    if (expenses.isNotEmpty && streak >= 2 && streak <= 365) {
      out.add((
        title: 'No-spend streak',
        detail: '$streak days without spending',
        value: streak.toDouble(),
      ));
    }

    // Budget pace: this month so far vs last month's full total,
    // prorated to today's date. value > 1 = spending faster.
    final thisMonthTotal = thisMonth.values.fold(0.0, (s, v) => s + v);
    final lastMonthFullEnd = DateTime(now.year, now.month, 0, 23, 59, 59);
    final lastMonthTotal = byCategory(
      lastMonthStart,
      lastMonthFullEnd,
    ).values.fold(0.0, (s, v) => s + v);
    if (lastMonthTotal > 0) {
      final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
      final expected = lastMonthTotal * now.day / daysInMonth;
      final pace = expected > 0 ? thisMonthTotal / expected : 0.0;
      out.add((
        title: 'Budget pace',
        detail: pace > 1
            ? 'Spending ${(pace * 100).round()}% of last month\'s pace'
            : 'On track at ${(pace * 100).round()}% of last month\'s pace',
        value: _r2(pace),
      ));
    }

    // Financial-year spend total (always present).
    final fy = financialYear(now);
    final range = fyRange(fy);
    final fyTotal = expenses
        .where(
          (t) => !t.date.isBefore(range.start) && t.date.isBefore(range.end),
        )
        .fold(0.0, (s, t) => s + t.amount);
    out.add((
      title: 'Spent in FY $fy',
      detail: '${lakhFormat(fyTotal)} total expenses this financial year',
      value: _r2(fyTotal),
    ));
    return out;
  }

  // ---- 12. Travel -------------------------------------------------------------

  /// Convert a foreign amount to INR at [rateToInr] (INR per unit).
  static double travelConvert(double amount, double rateToInr) =>
      _r2(amount * rateToInr);

  static double dailyAllowance({
    required double budget,
    required double spent,
    required int daysLeft,
  }) {
    final remaining = budget - spent;
    if (remaining <= 0) return 0;
    if (daysLeft <= 0) return _r2(remaining);
    return _r2(remaining / daysLeft);
  }

  // ---- 13. Household merge ----------------------------------------------------

  /// Merge a partner/household member's txns into mine, skipping
  /// duplicates (same UTR, or same amount+day+payee).
  static ({List<Txn> merged, int added, int duplicates}) mergeHouseholdTxns(
    List<Txn> mine,
    List<Txn> theirs,
  ) {
    final merged = List<Txn>.of(mine);
    var added = 0;
    var duplicates = 0;
    for (final t in theirs) {
      if (isDuplicateTxn(t, merged)) {
        duplicates++;
      } else {
        merged.add(t);
        added++;
      }
    }
    merged.sort((a, b) => b.date.compareTo(a.date));
    return (merged: merged, added: added, duplicates: duplicates);
  }

  // ---- 14. Indian formatting --------------------------------------------------

  /// Compact Indian format: ₹1.25 L, ₹2.40 Cr; below a lakh, Indian
  /// digit grouping (₹12,34,567 style for the grouped part).
  static String lakhFormat(double v, {String symbol = '₹'}) {
    final sign = v < 0 ? '-' : '';
    final abs = v.abs();
    if (abs >= 10000000) {
      return '$sign$symbol${(abs / 10000000).toStringAsFixed(2)} Cr';
    }
    if (abs >= 100000) {
      return '$sign$symbol${(abs / 100000).toStringAsFixed(2)} L';
    }
    final rounded = _r2(abs);
    final whole = rounded.floor();
    final paise = ((rounded - whole) * 100).round();
    var digits = whole.toString();
    if (digits.length > 3) {
      final last3 = digits.substring(digits.length - 3);
      var rest = digits.substring(0, digits.length - 3);
      final parts = <String>[];
      while (rest.length > 2) {
        parts.insert(0, rest.substring(rest.length - 2));
        rest = rest.substring(0, rest.length - 2);
      }
      if (rest.isNotEmpty) parts.insert(0, rest);
      digits = [...parts, last3].join(',');
    }
    final decimals = paise > 0 ? '.${paise.toString().padLeft(2, '0')}' : '';
    return '$sign$symbol$digits$decimals';
  }

  // ---- 15. UPI QR ---------------------------------------------------------------

  /// UPI deep-link payload for a QR code: upi://pay?pa=...&pn=...&cu=INR
  static String upiQrPayload({
    required String upiId,
    required String name,
    double? amount,
    String note = '',
  }) {
    final params = <String>[
      'pa=${Uri.encodeComponent(upiId.trim())}',
      'pn=${Uri.encodeComponent(name.trim())}',
      if (amount != null && amount > 0) 'am=${amount.toStringAsFixed(2)}',
      'cu=INR',
      if (note.trim().isNotEmpty) 'tn=${Uri.encodeComponent(note.trim())}',
    ];
    return 'upi://pay?${params.join('&')}';
  }
}
