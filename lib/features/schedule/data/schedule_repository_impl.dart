import 'dart:isolate';
import 'dart:typed_data';

import '../../../core/error/api_result.dart';
import '../../../core/error/failure.dart';
import '../domain/entities/parsed_schedule.dart';
import '../domain/repositories/schedule_repository.dart';
import 'parser/schedule_parser.dart';
import 'schedule_local_data_source.dart';

class ScheduleRepositoryImpl implements ScheduleRepository {
  final ScheduleLocalDataSource _local;
  final ScheduleParser _parser;
  ParsedSchedule? _cache;

  ScheduleRepositoryImpl(this._local, this._parser);

  @override
  Future<ApiResult<ParsedSchedule?>> importSchedule() async {
    final Uint8List? bytes;
    try {
      bytes = await _local.pickXlsx();
    } catch (e) {
      return const Err(StorageFailure('Could not open the schedule file.'));
    }
    if (bytes == null) return const Success(null);

    // Parse before storing so a bad file never replaces a good one.
    final parsed = await _parse(bytes);
    if (parsed case Err(:final failure)) return Err(failure);
    try {
      await _local.store(bytes);
    } catch (e) {
      return const Err(StorageFailure('Could not save the schedule file.'));
    }
    return Success(_cache = parsed.dataOrNull);
  }

  @override
  Future<ApiResult<ParsedSchedule?>> getSchedule() async {
    final cached = _cache;
    if (cached != null) return Success(cached);
    final Uint8List? bytes;
    try {
      bytes = await _local.readStored();
    } catch (e) {
      return const Err(StorageFailure('Could not read the stored schedule.'));
    }
    if (bytes == null) return const Success(null);
    final parsed = await _parse(bytes);
    if (parsed case Success(:final data)) _cache = data;
    return parsed;
  }

  /// Runs the CPU-heavy xlsx decode + parse on a background isolate.
  Future<ApiResult<ParsedSchedule>> _parse(List<int> bytes) async {
    final parser = _parser;
    try {
      return Success(await Isolate.run(() => parser.parse(bytes)));
    } on FormatException catch (e) {
      return Err(ParseFailure(e.message));
    } catch (e) {
      return const Err(
        ParseFailure(
          'This schedule file could not be read. Is it a valid .xlsx?',
        ),
      );
    }
  }
}
