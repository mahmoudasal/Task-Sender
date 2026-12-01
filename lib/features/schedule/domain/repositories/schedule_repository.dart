import '../../../../core/error/api_result.dart';
import '../entities/parsed_schedule.dart';

abstract interface class ScheduleRepository {
  /// Lets the user pick an .xlsx, validates it, and replaces the stored
  /// copy. Success(null) means the user cancelled.
  Future<ApiResult<ParsedSchedule?>> importSchedule();

  /// Downloads the workbook at [exportUrl], validates it, and replaces the
  /// stored copy. On failure the previous copy is kept.
  Future<ApiResult<ParsedSchedule>> downloadSchedule(String exportUrl);

  /// The stored schedule. Success(null) when nothing was imported yet.
  Future<ApiResult<ParsedSchedule?>> getSchedule();
}
