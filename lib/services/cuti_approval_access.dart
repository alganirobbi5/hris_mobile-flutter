class CutiApprovalAccess {
  const CutiApprovalAccess._();

  static bool isHrReadOnly({required bool isHr, required bool isSltAssigned}) =>
      isHr && !isSltAssigned;

  static bool canApprove({
    required bool isHr,
    required bool isLeaveLeader,
    bool isSlt = false,
    required bool isPending,
    required int leaderUserId,
    int? currentUserId,
  }) {
    final bool sltAssigned =
        (isLeaveLeader || isSlt) &&
        (leaderUserId == 0 || leaderUserId == currentUserId);
    if (isHrReadOnly(isHr: isHr, isSltAssigned: sltAssigned)) return false;
    if (!(isHr || isLeaveLeader || isSlt) || !isPending) return false;
    if (isHr) return sltAssigned;
    return sltAssigned;
  }
}
