import 'scheduled_files.dart';

/// A browser keeps them as long as its page is open.
ScheduledFiles platformScheduledFiles() => MemoryScheduledFiles();
