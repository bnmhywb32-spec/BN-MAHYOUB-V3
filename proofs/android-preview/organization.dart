import 'dart:math';
import 'package:sqflite_common/sqlite_api.dart';
import 'org_access.dart';

typedef Record = Map<String, Object?>;
class OrgError implements Exception {
  final String code;
  const OrgError(this.code);
}
class OrgStore {
  final Database db;
  OrgStore._(this.db);
  static Future<OrgStore> open(DatabaseFactory factory, String path) async {
    final db = await factory.openDatabase(path, options: OpenDatabaseOptions(
      version: 1,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys=ON'),
      onCreate: (db, _) async {
        await db.execute('CREATE TABLE company(id TEXT PRIMARY KEY, name TEXT NOT NULL, name_key TEXT NOT NULL UNIQUE, activity TEXT NOT NULL)');
        await db.execute('CREATE TABLE branch(id TEXT PRIMARY KEY, company_id TEXT NOT NULL REFERENCES company(id), name TEXT NOT NULL, name_key TEXT NOT NULL, UNIQUE(company_id,id), UNIQUE(company_id,name_key))');
        await db.execute('CREATE TABLE warehouse(id TEXT PRIMARY KEY, company_id TEXT NOT NULL, branch_id TEXT NOT NULL, name TEXT NOT NULL, name_key TEXT NOT NULL, FOREIGN KEY(company_id,branch_id) REFERENCES branch(company_id,id), UNIQUE(company_id,branch_id,name_key))');
        await db.execute("CREATE TABLE member(id TEXT PRIMARY KEY, company_id TEXT NOT NULL REFERENCES company(id), name TEXT NOT NULL, name_key TEXT NOT NULL, role TEXT NOT NULL CHECK(role IN ('owner','operator','viewer')), UNIQUE(company_id,name_key))");
        await db.execute("CREATE UNIQUE INDEX one_owner ON member(company_id) WHERE role='owner'");
      }));
    return OrgStore._(db);
  }
  static final _random = Random.secure();
  String _id() => List.generate(16, (_) => _random.nextInt(256).toRadixString(16).padLeft(2,'0')).join();
  String _name(String input) {
    final name = input.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty || name.length > 100) throw const OrgError('INVALID_NAME');
    return name;
  }
  Future<T> _write<T>(Future<T> Function(Transaction) fn) async {
    try { return await db.transaction(fn); }
    on DatabaseException catch(e) {
      if (e.isUniqueConstraintError()) throw const OrgError('DUPLICATE');
      rethrow;
    }
  }
  // Lab bootstrap only: local device owner is trusted for synthetic data.
  Future<String> createCompany(String name, String activity) => _write((tx) async {
    final n = _name(name); final a = _name(activity); final id = _id();
    await tx.insert('company', {'id':id,'name':n,'name_key':n.toLowerCase(),'activity':a});
    await tx.insert('member', {'id':_id(),'company_id':id,'name':'المالك','name_key':'المالك','role':'owner'});
    return id;
  });
  Future<List<Record>> companies() => db.query('company',orderBy:'name_key');
  Future<String> ownerFor(String company) async {
    final rows = await db.query('member', columns:['id'],where:"company_id=? AND role='owner'",whereArgs:[company]);
    if(rows.length!=1) throw const OrgError('DENIED');
    return rows.single['id'] as String;
  }
  Future<void> _authorize(DatabaseExecutor q,String company,String actor,OrgPermission permission) async {
    final rows=await q.query('member',columns:['role'],where:'id=? AND company_id=?',whereArgs:[actor,company]);
    if(rows.length!=1 || !OrgAccess.allows(rows.single['role'] as String?,permission)){
      throw const OrgError('DENIED');
    }
  }
  Future<String> addBranch(String company,String actor,String name) => _write((tx) async {
    await _authorize(tx,company,actor,OrgPermission.branchCreate); final n=_name(name); final id=_id();
    await tx.insert('branch',{'id':id,'company_id':company,'name':n,'name_key':n.toLowerCase()}); return id;
  });
  Future<String> addWarehouse(String company,String actor,String branch,String name) => _write((tx) async {
    await _authorize(tx,company,actor,OrgPermission.warehouseCreate);
    final rows=await tx.query('branch',columns:['id'],where:'id=? AND company_id=?',whereArgs:[branch,company]);
    if(rows.isEmpty) throw const OrgError('INVALID_BRANCH');
    final n=_name(name); final id=_id();
    await tx.insert('warehouse',{'id':id,'company_id':company,'branch_id':branch,'name':n,'name_key':n.toLowerCase()}); return id;
  });
  Future<String> addMember(String company,String actor,String name,String role) => _write((tx) async {
    await _authorize(tx,company,actor,OrgPermission.memberCreate);
    if(!['viewer','operator'].contains(role)) throw const OrgError('INVALID_ROLE');
    final n=_name(name); final id=_id();
    await tx.insert('member',{'id':id,'company_id':company,'name':n,'name_key':n.toLowerCase(),'role':role}); return id;
  });
  Future<List<Record>> branches(String company,String actor) => db.transaction((tx) async {
    await _authorize(tx,company,actor,OrgPermission.branchRead);
    return tx.query('branch',where:'company_id=?',whereArgs:[company],orderBy:'name_key');
  });
  Future<List<Record>> warehouses(String company,String actor) => db.transaction((tx) async {
    await _authorize(tx,company,actor,OrgPermission.warehouseRead);
    return tx.rawQuery('SELECT w.*, b.name AS branch_name FROM warehouse w JOIN branch b ON b.company_id=w.company_id AND b.id=w.branch_id WHERE w.company_id=? ORDER BY b.name_key,w.name_key',[company]);
  });
  Future<List<Record>> members(String company,String actor) => db.transaction((tx) async {
    await _authorize(tx,company,actor,OrgPermission.memberRead);
    return tx.query('member',where:'company_id=?',whereArgs:[company],orderBy:'name_key');
  });
  Future<void> close()=>db.close();
}
