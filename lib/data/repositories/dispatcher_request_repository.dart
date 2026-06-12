import '../../models/app_user_profile.dart';
import '../../models/monitoring_bus_model.dart';
import '../firebase/firebase_dispatcher_request_service.dart';

class DispatcherRequestRepository {
  final FirebaseDispatcherRequestService _requestService;

  DispatcherRequestRepository({
    FirebaseDispatcherRequestService? requestService,
  }) : _requestService =
      requestService ?? FirebaseDispatcherRequestService();

  Future<String> createRequest({
    required AppUserProfile driver,
    required MonitoringBusModel bus,
  }) {
    return _requestService.createRequest(
      driver: driver,
      bus: bus,
    );
  }
}
