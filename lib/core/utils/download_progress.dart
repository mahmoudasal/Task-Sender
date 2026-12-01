/// Called while downloading. [total] is null when the size is unknown.
typedef DownloadProgress = void Function(int received, int? total);
