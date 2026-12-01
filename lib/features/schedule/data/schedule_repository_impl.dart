import 'dart:isolate';
import 'dart:typed_data';

import '../../../core/error/api_result.dart';
import '../../../core/error/failure.dart';
import '../../../core/network/http_downloader.dart';
import '../domain/entities/parsed_schedule.dart';
import '../domain/repositories/schedule_repository.dart';
import 'parser/schedule_parser.dart';
import 'schedule_local_data_source.dart';
import 'schedule_remote_data_source.dart';

class ScheduleRepositoryImpl implements ScheduleRepository {
  final ScheduleLocalDataSource _local;
  final ScheduleRemoteDataSource _remote;
  final ScheduleParser _parser;
  ParsedSchedule? _cache;

  ScheduleRepositoryImpl(this._local, this._remote, this._parser);

  @override
  Future<ApiResult<ParsedSchedule>> downloadSchedule(String exportUrl) async {
    final Uint8List bytes;
    try {
      bytes = await _remote.download(exportUrl);
    } on DownloadException catch (e) {
      return Err(switch (e.error) {
        DownloadError.offline => const NetworkFailure(
          'No internet connection. Showing the last saved schedule.',
        ),
        DownloadError.notShared => const ValidationFailure(
          'The sheet is not public. In Google Sheets: Share → General '
          'access → "Anyone with the link" (Viewer).',
        ),
        DownloadError.notFound => const ValidationFailure(
          'That Google Sheet was not found. Check the link.',
        ),
        DownloadError.invalidContent => const ParseFailure(
          'The link did not return a spreadsheet.',
        ),
      });
    } catch (e) {
      return const Err(NetworkFailure('Could not download the schedule.'));
    }

    // Parse before storing so a bad download never replaces a good copy.
    final parsed = await _parse(bytes);
    if (parsed case Err(:final failure)) return Err(failure);
    try {
      await _local.store(bytes);
    } catch (e) {
      return const Err(StorageFailure('Could not save the schedule file.'));
    }
    final schedule = parsed.dataOrNull!;
    _cache = schedule;
    return Success(schedule);
  }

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
