import 'package:flutter_test/flutter_test.dart';
import 'package:v3preview/org_access.dart';
void main(){
  test('permission matrix is explicit and fails closed',(){
    final readers={OrgPermission.branchRead,OrgPermission.warehouseRead};
    for(final p in OrgPermission.values){
      expect(OrgAccess.allows('owner',p),true);
      expect(OrgAccess.allows('operator',p),readers.contains(p));
      expect(OrgAccess.allows('viewer',p),readers.contains(p));
      expect(OrgAccess.allows(null,p),false);
      expect(OrgAccess.allows('unknown',p),false);
    }
  });
}
