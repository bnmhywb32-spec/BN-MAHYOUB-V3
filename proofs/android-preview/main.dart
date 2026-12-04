import 'package:flutter/material.dart';
import 'runtime.dart' as runtime;

const demoDb = 'bn_v3_phone_preview_001.db';

Future<Map<String, Object?>> runLocalProof() async {
  final message = await runtime.proof(path: demoDb);
  final db = await runtime.factory().openDatabase(demoDb);
  try {
    final stock = await db.query('stock', orderBy: 'company');
    final sales = await db.rawQuery('SELECT COUNT(*) AS n FROM sales');
    final journal = await db.rawQuery('SELECT COUNT(*) AS n, SUM(debit-credit) AS balance FROM journal');
    final outbox = await db.rawQuery('SELECT COUNT(*) AS n FROM outbox');
    return {
      'message': message,
      'a': stock.firstWhere((row) => row['company'] == 'A')['qty'],
      'b': stock.firstWhere((row) => row['company'] == 'B')['qty'],
      'sales': sales.single['n'],
      'lines': journal.single['n'],
      'balance': journal.single['balance'],
      'outbox': outbox.single['n'],
    };
  } finally {
    await db.close();
  }
}

void main() => runApp(const PreviewApp());

class PreviewApp extends StatelessWidget {
  const PreviewApp({super.key, this.run = runLocalProof});
  final Future<Map<String, Object?>> Function() run;
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'بن مهيوب V3',
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFE30613)),
      scaffoldBackgroundColor: const Color(0xFFF4F5F7),
    ),
    home: Directionality(textDirection: TextDirection.rtl, child: PreviewHome(run: run)),
  );
}

class PreviewHome extends StatefulWidget {
  const PreviewHome({super.key, required this.run});
  final Future<Map<String, Object?>> Function() run;
  @override
  State<PreviewHome> createState() => _PreviewHomeState();
}

class _PreviewHomeState extends State<PreviewHome> {
  bool busy = false;
  Map<String, Object?>? result;
  String? error;
  Future<void> execute() async {
    if (busy) return;
    setState(() { busy = true; error = null; result = null; });
    try {
      final data = await widget.run();
      if (mounted) setState(() => result = data);
    } catch (_) {
      if (mounted) setState(() => error = 'تعذر اجتياز التجربة المحلية. لا توجد نتيجة نجاح معتمدة.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
  Widget metric(String label, Object? value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(children: [
      Expanded(child: Text(label)),
      Text(value?.toString() ?? '—', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 20)),
    ]),
  );
  @override
  Widget build(BuildContext context) {
    final data = result;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF111111),
        foregroundColor: Colors.white,
        title: const Text('بن مهيوب | V3', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: SafeArea(child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('مختبر التشغيل المحلي', style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text('نسخة تجريبية هندسية 0.0.1 — بيانات اصطناعية فقط، ليست للاستخدام التجاري.'),
          const SizedBox(height: 20),
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('تجربة بيع محفوظة', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('اختبار بيع قطعتين من مخزون تجريبي مكوّن من 10 قطع. يتحقق المحرك من حفظ البيع والقيد والمخزون ومنع التكرار والتراجع عند الفشل.'),
              const SizedBox(height: 16),
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: busy ? null : execute,
                icon: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.play_arrow_rounded),
                label: Text(busy ? 'جارٍ الاختبار' : 'تشغيل تجربة البيع'),
              )),
              if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: const TextStyle(color: Colors.red))),
              if (data != null) const Padding(padding: EdgeInsets.only(top: 12), child: Text('اجتازت التجربة المحلية الفحوص المحددة', style: TextStyle(color: Color(0xFF176B39), fontWeight: FontWeight.bold))),
            ]),
          )),
          const SizedBox(height: 12),
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('النتائج المقروءة من قاعدة البيانات', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              const Divider(),
              metric('المخزون المتبقي — المنشأة أ', data?['a']),
              metric('المخزون — المنشأة ب', data?['b']),
              metric('المبيعات المسجلة', data?['sales']),
              metric('سطور القيد المحاسبي', data?['lines']),
              metric('فرق المدين والدائن', data?['balance']),
              metric('العمليات في طابور الإرسال المحلي', data?['outbox']),
            ]),
          )),
          const SizedBox(height: 12),
          const Text('أغلق التطبيق وافتحه مجددًا ثم اضغط تشغيل التجربة للتحقق من استمرار البيانات وعدم تكرار البيع. وجود عملية في الطابور لا يعني مزامنتها مع جهاز آخر.'),
          const SizedBox(height: 12),
          const Text('هذه النسخة تعرض إثباتًا واحدًا فقط. لم تكتمل المحاسبة أو الأصناف أو نقطة البيع أو المزامنة الإنتاجية.'),
        ],
      )),
    );
  }
}
