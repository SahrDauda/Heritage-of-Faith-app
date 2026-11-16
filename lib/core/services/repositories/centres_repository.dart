import '../../models/centre.dart';

abstract class CentresRepository {
  Future<List<Centre>> getCentres();
  Future<Centre?> getCentreById(String id);
  Future<List<Centre>> searchCentres(String query);
}

