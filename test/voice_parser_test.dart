import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/core/voice_parser.dart';

void main() {
  final now = DateTime(2026, 12, 26);
  List<VoiceDraft> parse(String text,
          {Map<String, String> learned = const {}}) =>
      VoiceParser.parse(text,
          wallets: const ['Cash', 'Bank', 'UPI', 'HDFC'],
          learned: learned,
          now: now);

  group('basic expense / income', () {
    test('chai 40', () {
      final d = parse('chai 40').single;
      expect(d.amount, 40);
      expect(d.category, 'Food');
      expect(d.type, VoiceEntryType.expense);
    });
    test('amount first', () {
      final d = parse('500 petrol').single;
      expect(d.amount, 500);
      expect(d.category, 'Travel');
    });
    test('salary mili', () {
      final d = parse('salary mili 10000').single;
      expect(d.type, VoiceEntryType.income);
      expect(d.category, 'Salary');
      expect(d.amount, 10000);
    });
    test('salary bank me', () {
      final d = parse('salary 10000 mili bank me').single;
      expect(d.type, VoiceEntryType.income);
      expect(d.wallet, 'Bank');
    });
    test('bonus mila', () {
      expect(parse('bonus 5000 mila').single.type, VoiceEntryType.income);
    });
    test('no amount never guessed', () {
      final d = parse('chai').single;
      expect(d.amount, isNull);
      expect(d.category, 'Food');
    });
    test('empty', () => expect(parse(''), isEmpty));
    test('ek chai 40 single amount', () {
      final ds = parse('ek chai 40');
      expect(ds.length, 1);
      expect(ds.single.amount, 40);
    });
    test('digit formats', () {
      expect(parse('khana 1,500').single.amount, 1500);
      expect(parse('khana 500/-').single.amount, 500);
      expect(parse('salary mili 2.5k').single.amount, 2500);
      expect(parse('khana 1.5 hazar').single.amount, 1500);
      expect(parse('khana ₹250').single.amount, 250);
    });
  });

  group('multi entry', () {
    test('chai 40 aur auto 120', () {
      final ds = parse('chai 40 aur auto 120');
      expect(ds.length, 2);
      expect(ds[0].amount, 40);
      expect(ds[0].category, 'Food');
      expect(ds[1].amount, 120);
      expect(ds[1].category, 'Travel');
    });
    test('amount-first multi', () {
      final ds = parse('500 petrol aur 200 khana');
      expect(ds.length, 2);
      expect(ds[0].category, 'Travel');
      expect(ds[1].category, 'Food');
    });
    test('shared date propagates', () {
      final ds = parse('kal chai 40 aur auto 120');
      expect(ds[0].date, DateTime(2026, 12, 25));
      expect(ds[1].date, DateTime(2026, 12, 25));
    });
    test('three entries', () {
      final ds = parse('chai 40 aur auto 120 aur khana 250');
      expect(ds.length, 3);
    });
  });

  group('word amounts', () {
    final cases = <String, double>{
      'pachas': 50, 'sau': 100, 'do sau': 200, 'do sau pachas': 250,
      'dhai sau': 250, 'dedh sau': 150, 'sava sau': 125, 'paune sau': 75,
      'paune do sau': 175, 'sadhe teen sau': 350, 'teen hazar': 3000,
      'dhai hazar': 2500, 'dedh hazar': 1500, 'sadhe paanch hazar': 5500,
      'do hazar paanch sau': 2500, 'das hazar': 10000, 'ek lakh': 100000,
      'dhai lakh': 250000, 'bees': 20, 'tees': 30, 'chaalees': 40,
      'saath': 60, 'sattar': 70, 'assi': 80, 'nabbe': 90,
      'baso': 200, 'transo': 300, 'panso': 500, 'dodhso': 150,
      'adhiso': 250, 'fifty': 50, 'two hundred': 200,
      'two hundred fifty': 250, 'five thousand': 5000,
      'twenty five': 25, 'ninety nine': 99,
      'paanch rupaye': 5, 'das rupaye': 10,
    };
    cases.forEach((words, value) {
      test('khana $words = $value', () {
        final d = parse('khana $words').single;
        expect(d.amount, value, reason: words);
        expect(d.amountFromWords, isTrue);
      });
    });
    test('dhai sau ka khana', () {
      expect(parse('dhai sau ka khana').single.amount, 250);
    });
    test('sadhe teen hazar salary mili', () {
      final d = parse('sadhe teen hazar salary mili').single;
      expect(d.amount, 3500);
      expect(d.type, VoiceEntryType.income);
    });
  });

  group('scripts', () {
    test('devanagari digits', () {
      final d = parse('चाय ४०').single;
      expect(d.amount, 40);
      expect(d.category, 'Food');
    });
    test('devanagari words', () {
      expect(parse('दो सौ पचास का खाना').single.amount, 250);
      expect(parse('ढाई सौ').single.amount, 250);
    });
    test('gujarati digits', () {
      final d = parse('ચા ૪૦').single;
      expect(d.amount, 40);
      expect(d.category, 'Food');
    });
    test('gujarati fused hundreds', () {
      expect(parse('બસો').single.amount, 200);
      expect(parse('અઢીસો').single.amount, 250);
    });
  });

  group('udhaar and transfer', () {
    test('udhaar diya', () {
      final d = parse('rahul ko 500 udhaar diye').single;
      expect(d.type, VoiceEntryType.udhaarDiya);
      expect(d.person, 'Rahul');
      expect(d.amount, 500);
    });
    test('udhaar liya', () {
      final d = parse('rahul se 500 udhaar liye').single;
      expect(d.type, VoiceEntryType.udhaarLiya);
      expect(d.person, 'Rahul');
    });
    test('udhaar wapas', () {
      final d = parse('rahul ne 500 wapas diye').single;
      expect(d.type, VoiceEntryType.udhaarWapas);
      expect(d.person, 'Rahul');
    });
    test('transfer cash to bank', () {
      final d = parse('cash se bank me 5000 dala').single;
      expect(d.type, VoiceEntryType.transfer);
      expect(d.wallet, 'Cash');
      expect(d.toWallet, 'Bank');
      expect(d.amount, 5000);
    });
    test('transfer bank to upi', () {
      final d = parse('bank se upi me 2000 transfer kiya').single;
      expect(d.type, VoiceEntryType.transfer);
      expect(d.wallet, 'Bank');
      expect(d.toWallet, 'UPI');
    });
  });

  group('dates and wallets', () {
    test('kal = yesterday', () {
      final d = parse('kal petrol 500 UPI se').single;
      expect(d.date, DateTime(2026, 12, 25));
      expect(d.wallet, 'UPI');
      expect(d.category, 'Travel');
    });
    test('aaj = today', () {
      expect(parse('aaj khana 250').single.date, DateTime(2026, 12, 26));
    });
    test('parso = 2 days ago', () {
      expect(parse('parso khana 300').single.date, DateTime(2026, 12, 24));
    });
    test('3 din pehle', () {
      final d = parse('3 din pehle petrol 500').single;
      expect(d.date, DateTime(2026, 12, 23));
      expect(d.amount, 500);
    });
    test('12 tarikh', () {
      final d = parse('12 tarikh bijli bill 800').single;
      expect(d.date, DateTime(2026, 12, 12));
      expect(d.category, 'Bills');
      expect(d.amount, 800);
    });
    test('wallet types', () {
      expect(parse('khana 300 cash').single.wallet, 'Cash');
      expect(parse('khana 300 gpay se').single.wallet, 'UPI');
      expect(parse('khana 300 card se').single.wallet, 'Card');
      expect(parse('khana 300 hdfc se').single.wallet, 'HDFC');
    });
  });

  group('categories', () {
    final cases = <String, String>{
      'coffee 100': 'Food', 'sabzi 200': 'Food', 'doodh 60': 'Food',
      'kirana 1500': 'Food', 'zomato 450': 'Food', 'nashta 80': 'Food',
      'auto 120': 'Travel', 'petrol 500': 'Travel', 'bus 30': 'Travel',
      'metro 50': 'Travel', 'uber 300': 'Travel', 'parking 40': 'Travel',
      'rent 8000': 'Rent', 'kiraya 8000': 'Rent', 'bhadu 7000': 'Rent',
      'bijli 900': 'Bills', 'recharge 299': 'Bills', 'wifi 600': 'Bills',
      'emi 12000': 'Bills', 'kapde 2000': 'Shopping',
      'amazon 999': 'Shopping', 'shoes 1500': 'Shopping',
      'dawai 350': 'Health', 'doctor 500': 'Health',
      'hospital 5000': 'Health', 'fees 10000': 'Education',
      'tuition 2000': 'Education', 'book 400': 'Education',
      'movie 300': 'Entertainment', 'netflix 199': 'Entertainment',
      'party 1000': 'Entertainment',
    };
    cases.forEach((text, cat) {
      test('$text -> $cat', () {
        expect(parse(text).single.category, cat);
      });
    });
    test('unknown category guessed Other', () {
      final d = parse('xyzabc 100').single;
      expect(d.category, 'Other');
      expect(d.categoryGuessed, isTrue);
    });
    test('learned keyword wins', () {
      final d = parse('chai 40', learned: {'chai': 'Shopping'}).single;
      expect(d.category, 'Shopping');
      expect(d.keyword, 'chai');
    });
  });
}
