import 'package:flutter/material.dart';
import 'package:sqflite_common/sqlite_api.dart';
import 'runtime.dart' as runtime show factory;
import 'proof_status.dart';

final maxMoney = BigInt.parse('9223372036854775807');
BigInt amount(int milli, String unitPrice) {
  final price = BigInt.parse(unitPrice);
  if (milli <= 0 || price < BigInt.zero || price > maxMoney) {
    throw StateError('INVALID_AMOUNT');
  }
  final result = (BigInt.from(milli) * price + BigInt.from(500)) ~/ BigInt.from(1000);
  if (result > maxMoney) throw StateError('AMOUNT_OVERFLOW');
  return result;
}
void require(bool value, String label) {
  if (!value) throw StateError('CHECK_FAILED: $label');
}
Future<void> rejects(Future<Object?> Function() action, String reason) async {
  try { await action(); } on StateError catch (e) {
    if (e.message == reason) return;
    rethrow;
  }
  throw StateError('EXPECTED_REJECTION: $reason');
}
Future<Database> open() => runtime.factory().openDatabase('v3_fractional_gate_v1.db',
  options: OpenDatabaseOptions(version: 1, onCreate: (db, _) async {
    await db.execute('CREATE TABLE stock(company TEXT PRIMARY KEY, qty INTEGER NOT NULL CHECK(qty>=0))');
    await db.execute('CREATE TABLE sales(id TEXT PRIMARY KEY, qty INTEGER NOT NULL, price TEXT NOT NULL, remaining INTEGER NOT NULL)');
    await db.execute('CREATE TABLE journal(id TEXT NOT NULL, account TEXT NOT NULL, debit INTEGER NOT NULL, credit INTEGER NOT NULL, PRIMARY KEY(id,account))');
    await db.execute('CREATE TABLE outbox(id TEXT PRIMARY KEY)');
    await db.execute('CREATE TABLE complete(id INTEGER PRIMARY KEY)');
    await db.insert('stock', {'company':'A','qty':10000});
    await db.insert('stock', {'company':'B','qty':10000});
  }));
Future<int> sell(Database db, String id, int qty, String price,
    {String company = 'A', String actor = 'cashier-A', bool fail = false}) async {
  if (company != 'A' || actor != 'cashier-A') throw StateError('DENIED');
  final revenue = amount(qty, price);
  final cost = amount(qty, '60');
  return db.transaction((tx) async {
    final old = await tx.query('sales', where:'id=?', whereArgs:[id]);
    if (old.isNotEmpty) {
      if (old.single['qty'] != qty || old.single['price'] != price) throw StateError('IDEMPOTENCY_CONFLICT');
      return old.single['remaining'] as int;
    }
    if (await tx.rawUpdate("UPDATE stock SET qty=qty-? WHERE company='A' AND qty>=?", [qty,qty]) != 1) {
      throw StateError('INSUFFICIENT_STOCK');
    }
    final remaining = (await tx.query('stock', where:'company=?',whereArgs:['A'])).single['qty'] as int;
    await tx.insert('sales', {'id':id,'qty':qty,'price':price,'remaining':remaining});
    final rows = [('cash',revenue,BigInt.zero),('revenue',BigInt.zero,revenue),
      ('cogs',cost,BigInt.zero),('inventory',BigInt.zero,cost)];
    for (final row in rows) {
      await tx.rawInsert('INSERT INTO journal VALUES(?,?,CAST(? AS INTEGER),CAST(? AS INTEGER))',
        [id,row.$1,row.$2.toString(),row.$3.toString()]);
    }
    await tx.insert('outbox', {'id':id});
    if (fail) throw StateError('INJECTED_FAILURE');
    return remaining;
  });
}
Future<void> verify(Database db) async {
  final stocks = await db.query('stock', orderBy:'company');
  require(stocks[0]['qty']==8625 && stocks[1]['qty']==10000, 'stock isolation and exact quantities');
  require((await db.query('sales')).length==2, 'two sales');
  require((await db.query('outbox')).length==2, 'two outbox records');
  final rows=await db.rawQuery("SELECT id, account, CAST(debit AS TEXT) AS d, CAST(credit AS TEXT) AS c, typeof(debit) AS dt, typeof(credit) AS ct FROM journal");
  require(rows.length==8, 'eight journal lines');
  for (final id in ['fraction','large']) {
    final lines=rows.where((row)=>row['id']==id).toList();
    final expectedRevenue=id=='fraction'?'13':'11258999068426241';
    final expectedCost=id=='fraction'?'8':'75';
    require(lines.length==4, 'four lines per sale');
    for(final row in lines) {
      final account=row['account'];
      final expectedD=account=='cash'?expectedRevenue:account=='cogs'?expectedCost:'0';
      final expectedC=account=='revenue'?expectedRevenue:account=='inventory'?expectedCost:'0';
      require(row['dt']=='integer' && row['ct']=='integer' && row['d']==expectedD && row['c']==expectedC,'exact stored amount');
    }
    final balance=lines.fold(BigInt.zero,(s,row)=>s+BigInt.parse(row['d'] as String)-BigInt.parse(row['c'] as String));
    require(balance==BigInt.zero,'balanced sale');
  }
  require(await sell(db,'fraction',125,'100')==9875,'stable replay outcome');
  require(await sell(db,'large',1250,'9007199254740993')==8625,'large replay');
  require((await db.query('sales')).length==2,'no replay duplication');
}
Future<String> proof() async {
  require(amount(1000,'9223372036854775807')==maxMoney,'signed 64-bit boundary');
  await rejects(() async => amount(1001,'9223372036854775807'),'AMOUNT_OVERFLOW');
  var db=await open();
  try {
    if ((await db.query('complete')).isNotEmpty) {
      await verify(db);
      return 'PASS: persisted sale verified after relaunch';
    }
    require(await sell(db,'fraction',125,'100')==9875,'fraction');
    require(await sell(db,'large',1250,'9007199254740993')==8625,'large');
    await rejects(()=>sell(db,'fraction',126,'100'),'IDEMPOTENCY_CONFLICT');
    await rejects(()=>sell(db,'denied',125,'100',company:'B'),'DENIED');
    await rejects(()=>sell(db,'fail',125,'100',fail:true),'INJECTED_FAILURE');
    await rejects(()=>sell(db,'oversell',10000,'100'),'INSUFFICIENT_STOCK');
    await verify(db);
    await db.insert('complete',{'id':1});
    await db.close();
    db=await open();
    await verify(db);
    return 'PASS: durable sale saved; relaunch to verify persistence';
  } finally {
    await db.close();
  }
}
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final result = coordinateProof(proof).then((message) {
    debugPrint('BN_V3_PROOF: $message');
    return message;
  });
  result.then<void>((_) {}, onError:(Object error) { debugPrint('BN_V3_PROOF: FAIL: $error'); });
  runApp(MaterialApp(home:Scaffold(body:Center(child:FutureBuilder<String>(
    future:result,builder:(context,snapshot)=>Text(snapshot.hasError?'FAIL: ${snapshot.error}':snapshot.data??'RUNNING'),
  )))));
}
