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
    if (!(isHr || isLeaveLeader || isSlt) || !isPending) return false;
    if (isHr) return true;
    return leaderUserId == 0 || leaderUserId == currentUserId;
  }
}
