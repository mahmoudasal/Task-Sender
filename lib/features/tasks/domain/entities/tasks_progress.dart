/// Progress of getting the tasks from Google Drive.
sealed class TasksProgress {
  const TasksProgress();
}

/// Downloading a single .zip: bytes so far / total (null if unknown).
class ZipDownloadProgress extends TasksProgress {
  final int receivedBytes;
  final int? totalBytes;
  const ZipDownloadProgress(this.receivedBytes, this.totalBytes);
}

/// The .zip is downloaded and being unpacked.
class ZipExtracting extends TasksProgress {
  const ZipExtracting();
}

/// Reading the shared folder's structure (before files are known).
class FolderScanning extends TasksProgress {
  final int foldersRead;
  const FolderScanning(this.foldersRead);
}

/// Downloading the PDFs of a shared folder one by one.
class FolderDownloadProgress extends TasksProgress {
  final int filesDone;
  final int filesTotal;
  const FolderDownloadProgress(this.filesDone, this.filesTotal);
}

typedef TasksProgressCallback = void Function(TasksProgress progress);
