import '../../models/live_status.dart';

abstract class LiveRepository {
  Future<LiveStatus> getLiveStatus();
}

