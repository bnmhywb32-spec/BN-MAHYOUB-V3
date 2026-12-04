import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:v3preview/organization.dart';

void main(){
  test('durable scope, owner checks, duplicates and invalid branch',()async{
    sqfliteFfiInit();
    final dir=await Directory.systemTemp.createTemp('org-proof');
    final path='${dir.path}/org.db';
    var s=await OrgStore.open(databaseFactoryFfi,path);
    try{
      final a=await s.createCompany('متجر أ','تجزئة');
      final b=await s.createCompany('متجر ب','جملة');
      final oa=await s.ownerFor(a),ob=await s.ownerFor(b);
      final ba=await s.addBranch(a,oa,'الرئيسي');
      final bb=await s.addBranch(b,ob,'الرئيسي');
      await s.addWarehouse(a,oa,ba,'مخزن 1');
      final v=await s.addMember(a,oa,'موظف قراءة','viewer');
      final op=await s.addMember(a,oa,'موظف','operator');
      Matcher reason(String code)=>throwsA(isA<OrgError>().having((e)=>e.code,'code',code));
      await expectLater(s.createCompany(' متجر أ ','تجزئة'),reason('DUPLICATE'));
      await expectLater(s.addBranch(a,oa,' الرئيسي '),reason('DUPLICATE'));
      await expectLater(s.addWarehouse(a,oa,bb,'غير صحيح'),reason('INVALID_BRANCH'));
      await expectLater(s.addBranch(a,v,'مرفوض'),reason('DENIED'));
      await expectLater(s.addBranch(a,op,'مرفوض'),reason('DENIED'));
      await expectLater(s.addMember(a,oa,'آخر','owner'),reason('INVALID_ROLE'));
      await expectLater(s.members(a,v),reason('DENIED'));
      await expectLater(s.branches(b,oa),reason('DENIED'));
      expect((await s.branches(a,v)).single['id'],ba);
      expect(await s.warehouses(b,ob),isEmpty);
      await s.close();s=await OrgStore.open(databaseFactoryFfi,path);
      expect((await s.companies()).length,2);
      expect((await s.warehouses(a,oa)).single['branch_id'],ba);
      expect((await s.branches(b,ob)).single['id'],bb);
      expect((await s.members(a,oa)).length,3);
    }finally{await s.close();await dir.delete(recursive:true);}
  });
}
