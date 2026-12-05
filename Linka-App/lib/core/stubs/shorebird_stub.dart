// Stub for web platform — Shorebird is not supported on web
enum UpdateStatus { upToDate, outdated, restartNeeded }

class ShorebirdUpdater {
  Future<UpdateStatus> checkForUpdate() async => UpdateStatus.upToDate;
  Future<void> update() async {}
}
