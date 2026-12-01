import '../../../../core/error/api_result.dart';
import '../entities/parsed_schedule.dart';

abstract interface class ScheduleRepository {
  /// Lets the user pick an .xlsx, validates it, and replaces the stored
  /// copy. Success(null) means the user cancelled.
  Future<ApiResult<ParsedSchedule?>> importSchedule();

  /// The stored schedule. Success(null) when nothing was imported yet.
  Future<ApiResult<ParsedSchedule?>> getSchedule();
}
