class CutiApprovalAccess {
  const CutiApprovalAccess._();

  static bool canApprove({
    required bool isHr,
    required bool isLeaveLeader,
    bool isSlt = false,
    required bool isPending,
    required int leaderUserId,
    int? currentUserId,
  }) {
    // HR hanya read-only; persetujuan cuti/izin hanya oleh SLT/Leader.
    if (isHr) return false;
    if (!(isLeaveLeader || isSlt) || !isPending) return false;
    return leaderUserId == 0 || leaderUserId == currentUserId;
  }
}
