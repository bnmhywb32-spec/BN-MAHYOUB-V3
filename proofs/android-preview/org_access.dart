// Isolated organization lab policy, not authentication.
// Membership role is resolved from storage, never supplied by the caller.
enum OrgPermission { branchRead, branchCreate, warehouseRead, warehouseCreate, memberRead, memberCreate }
enum OrgRole { owner, operator, viewer }
class OrgAccess {
  static const _grants = <OrgRole, Set<OrgPermission>>{
    OrgRole.owner: {OrgPermission.branchRead, OrgPermission.branchCreate,
      OrgPermission.warehouseRead, OrgPermission.warehouseCreate,
      OrgPermission.memberRead, OrgPermission.memberCreate},
    OrgRole.operator: {OrgPermission.branchRead, OrgPermission.warehouseRead},
    OrgRole.viewer: {OrgPermission.branchRead, OrgPermission.warehouseRead},
  };
  static bool allows(String? storedRole, OrgPermission permission) {
    final role = OrgRole.values.where((r) => r.name == storedRole).firstOrNull;
    return role != null && (_grants[role]?.contains(permission) ?? false);
  }
}
